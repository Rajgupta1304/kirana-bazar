import React, { useState } from 'react';
import { ShoppingBag, ArrowRight, CheckCircle2, Clock, Bike, Store, X, Search, Printer, XCircle } from 'lucide-react';

export default function OrderFulfillment({ orders, onUpdateOrderStatus, onAssignRider, currentUser, drivers = [] }) {
  const [assignModalOpen, setAssignModalOpen] = useState(false);
  const [selectedOrderId, setSelectedOrderId] = useState(null);
  const [viewMode, setViewMode] = useState('ACTIVE'); // ACTIVE | COMPLETED | CANCELLED
  const [searchTerm, setSearchTerm] = useState('');

  const isShopkeeper = currentUser?.role === 'Shopkeeper' || currentUser?.role === 'Store Manager';

  const getStatus = (o) => (o.orderStatus || o.status || 'PLACED').toUpperCase();

  const visibleOrders = orders.filter(o => {
    if (isShopkeeper) {
      const matchesStore = (currentUser.storeId && o.storeId === currentUser.storeId)
        || o.shopkeeperId === currentUser.id
        || o.items?.some(i => i.shopkeeperId === currentUser.id);
      if (!matchesStore) return false;
    }
    if (searchTerm.trim()) {
      const q = searchTerm.trim().toLowerCase();
      const hit = (o.id || '').toLowerCase().includes(q)
        || (o.customerName || '').toLowerCase().includes(q)
        || (o.customerPhone || '').toLowerCase().includes(q)
        || (o.address || '').toLowerCase().includes(q);
      if (!hit) return false;
    }
    return true;
  });

  const activeOrders = visibleOrders.filter(o => !['DELIVERED', 'CANCELLED', 'REJECTED'].includes(getStatus(o)));
  const completedOrders = visibleOrders.filter(o => getStatus(o) === 'DELIVERED');
  const cancelledOrders = visibleOrders.filter(o => ['CANCELLED', 'REJECTED'].includes(getStatus(o)));

  const columns = [
    { id: 'NEW', title: 'New Orders', color: 'border-yellow-400 bg-yellow-50/50 text-yellow-900', badge: 'bg-yellow-400 text-black', statuses: ['PLACED', 'PENDING'] },
    { id: 'CONFIRMED', title: 'Confirmed', color: 'border-blue-400 bg-blue-50/50 text-blue-900', badge: 'bg-blue-600 text-white', statuses: ['CONFIRMED', 'ACCEPTED'] },
    { id: 'PICKING', title: 'Picking & Packing', color: 'border-indigo-400 bg-indigo-50/50 text-indigo-900', badge: 'bg-indigo-600 text-white', statuses: ['PICKING', 'PREPARING', 'PACKED'] },
    { id: 'READY', title: 'Ready / Dispatch', color: 'border-purple-400 bg-purple-50/50 text-purple-900', badge: 'bg-purple-600 text-white', statuses: ['READY_FOR_PICKUP', 'ASSIGNED_TO_RIDER', 'READY', 'PICKED_UP', 'OUT_FOR_DELIVERY'] }
  ];

  const getElapsedMinutes = (createdAt) => {
    if (!createdAt) return 0;
    const ms = Date.now() - new Date(createdAt).getTime();
    return Math.max(0, Math.floor(ms / 60000));
  };

  const getNextStatus = (current) => {
    switch (current) {
      case 'PLACED':
      case 'PENDING': return 'CONFIRMED';
      case 'CONFIRMED':
      case 'ACCEPTED': return 'PICKING';
      case 'PICKING':
      case 'PREPARING': return 'PACKED';
      case 'PACKED':
      case 'READY': return 'READY_FOR_PICKUP';
      case 'ASSIGNED_TO_RIDER': return 'PICKED_UP';
      default: return null;
    }
  };

  const getActionButtonLabel = (nextStatus) => {
    switch (nextStatus) {
      case 'CONFIRMED': return 'Accept Order';
      case 'PICKING': return 'Start Picking';
      case 'PACKED': return 'Mark Packed';
      case 'READY_FOR_PICKUP': return 'Mark Ready for Pickup';
      case 'PICKED_UP': return 'Handover to Rider';
      default: return `Move to ${nextStatus}`;
    }
  };

  const handlePrintSlip = (order) => {
    const win = window.open('', '_blank', 'width=420,height=640');
    if (!win) return;
    const itemsHtml = (order.items || []).map(i => `
      <tr>
        <td style="padding:4px 0;">${i.quantity} × ${i.name}</td>
        <td style="text-align:right;padding:4px 0;">₹${(Number(i.unitPrice || i.price || 0) * Number(i.quantity || 1)).toFixed(0)}</td>
      </tr>
    `).join('');
    win.document.write(`<!doctype html><html><head><title>Invoice #${order.id}</title></head><body style="font-family:system-ui,sans-serif;padding:16px;max-width:360px;margin:0 auto;">
      <h2 style="margin:0;">DMR Kirana's</h2>
      <p style="margin:2px 0 12px;font-size:12px;color:#555;">Packing Slip & Customer Invoice</p>
      <hr/>
      <p style="font-size:12px;margin:6px 0;"><strong>Order:</strong> #${order.id}<br/>
      <strong>Date:</strong> ${new Date(order.createdAt || Date.now()).toLocaleString('en-IN')}<br/>
      <strong>Customer:</strong> ${order.customerName} (${order.customerPhone || ''})<br/>
      <strong>Address:</strong> ${order.address}<br/>
      <strong>Payment:</strong> ${order.paymentMethod || 'COD'} (${order.paymentStatus || 'PENDING'})</p>
      ${order.deliveryInstructions ? `<p style="font-size:11px;background:#fef3c7;padding:6px;border-radius:6px;"><strong>Note:</strong> ${order.deliveryInstructions}</p>` : ''}
      <hr/>
      <table style="width:100%;font-size:12px;border-collapse:collapse;">${itemsHtml}</table>
      <hr/>
      <table style="width:100%;font-size:12px;">
        <tr><td>Item Total</td><td style="text-align:right;">₹${order.totalAmount || 0}</td></tr>
        ${order.discountAmount > 0 ? `<tr><td>Coupon (${order.couponCode})</td><td style="text-align:right;color:green;">-₹${order.discountAmount}</td></tr>` : ''}
        <tr><td>Delivery Fee</td><td style="text-align:right;">${(order.deliveryFee || 0) > 0 ? '₹' + order.deliveryFee : 'FREE'}</td></tr>
        ${order.tip > 0 ? `<tr><td>Rider Tip</td><td style="text-align:right;">₹${order.tip}</td></tr>` : ''}
        <tr><td><strong>Grand Total</strong></td><td style="text-align:right;"><strong>₹${order.grandTotal}</strong></td></tr>
      </table>
      <script>window.onload = () => { window.print(); };</script>
    </body></html>`);
    win.document.close();
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
        <div>
          <div className="flex items-center gap-2">
            <h1 className="text-2xl font-black text-gray-900 tracking-tight">Order Fulfillment & Dispatch</h1>
            {isShopkeeper && (
              <span className="px-2.5 py-1 bg-amber-100 text-amber-800 rounded-lg text-xs font-black flex items-center gap-1 border border-amber-200">
                <Store className="w-3.5 h-3.5" /> {currentUser.shopName || 'Store Orders'}
              </span>
            )}
          </div>
          <p className="text-xs text-gray-500">Live 10-minute SLA order queue with packing slips & rider dispatch</p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="relative">
            <Search className="w-3.5 h-3.5 text-gray-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              placeholder="Search #ID, customer, phone..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              className="pl-8 pr-3 py-2 bg-white border border-gray-200 rounded-xl text-xs outline-none focus:border-green-600 w-56"
            />
          </div>
          <div className="flex bg-white border border-gray-200 rounded-xl p-1 text-xs font-bold">
            <button onClick={() => setViewMode('ACTIVE')} className={`px-3 py-1.5 rounded-lg transition ${viewMode === 'ACTIVE' ? 'bg-gray-900 text-white' : 'text-gray-600 hover:bg-gray-100'}`}>
              Live ({activeOrders.length})
            </button>
            <button onClick={() => setViewMode('COMPLETED')} className={`px-3 py-1.5 rounded-lg transition ${viewMode === 'COMPLETED' ? 'bg-green-700 text-white' : 'text-gray-600 hover:bg-gray-100'}`}>
              Delivered ({completedOrders.length})
            </button>
            <button onClick={() => setViewMode('CANCELLED')} className={`px-3 py-1.5 rounded-lg transition ${viewMode === 'CANCELLED' ? 'bg-red-600 text-white' : 'text-gray-600 hover:bg-gray-100'}`}>
              Cancelled ({cancelledOrders.length})
            </button>
          </div>
        </div>
      </div>

      {/* Live Kanban View */}
      {viewMode === 'ACTIVE' ? (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 items-start">
          {columns.map((col) => {
            const colOrders = activeOrders.filter(o => col.statuses.includes(getStatus(o)));

            return (
              <div key={col.id} className={`rounded-2xl p-4 border-2 ${col.color} space-y-3 min-h-[500px]`}>
                <div className="flex items-center justify-between border-b pb-2 border-current/20">
                  <h3 className="font-extrabold text-xs uppercase tracking-wider">{col.title}</h3>
                  <span className={`px-2 py-0.5 rounded-full text-[10px] font-black ${col.badge}`}>
                    {colOrders.length}
                  </span>
                </div>

                <div className="space-y-3">
                  {colOrders.length === 0 ? (
                    <p className="text-[11px] text-gray-400 text-center py-8">No orders in this stage.</p>
                  ) : (
                    colOrders.map((order) => {
                      const status = getStatus(order);
                      const nextStatus = getNextStatus(status);
                      const mins = getElapsedMinutes(order.createdAt);
                      const slaClass = mins >= 10
                        ? 'bg-red-100 text-red-700 border-red-200'
                        : mins >= 5
                          ? 'bg-amber-100 text-amber-800 border-amber-200'
                          : 'bg-emerald-100 text-emerald-700 border-emerald-200';

                      return (
                        <div key={order.id} className="bg-white rounded-xl p-3.5 shadow-sm border border-gray-100 space-y-2 text-xs text-gray-800">
                          <div className="flex items-center justify-between font-extrabold">
                            <span className="text-gray-900">#{order.id}</span>
                            <div className="flex items-center gap-1.5">
                              <span className={`px-1.5 py-0.5 rounded-md text-[10px] font-black border flex items-center gap-0.5 ${slaClass}`} title="Elapsed SLA time">
                                <Clock className="w-2.5 h-2.5" /> {mins}m
                              </span>
                              <span className="text-green-700">₹{order.grandTotal}</span>
                              <button
                                onClick={() => handlePrintSlip(order)}
                                className="p-1 text-gray-400 hover:text-gray-700 rounded"
                                title="Print Packing Slip / Invoice"
                              >
                                <Printer className="w-3.5 h-3.5" />
                              </button>
                            </div>
                          </div>

                          <div className="space-y-0.5 text-[11px]">
                            <p className="font-bold text-gray-900">{order.customerName} <span className="text-[10px] font-semibold text-gray-400">({order.paymentMethod || 'COD'})</span></p>
                            <p className="text-gray-500 truncate">{order.address}</p>
                            {order.deliveryInstructions && (
                              <p className="text-[10px] text-amber-700 bg-amber-50 px-1.5 py-0.5 rounded font-semibold mt-0.5">Note: {order.deliveryInstructions}</p>
                            )}
                            <p className="text-gray-400 font-bold uppercase mt-1">Status: {status}</p>
                          </div>

                          <div className="bg-gray-50 p-2 rounded-lg text-[11px] space-y-0.5 border border-gray-100">
                            {order.items?.map((item, idx) => (
                              <div key={idx} className="flex justify-between">
                                <span className="truncate max-w-[140px]">{item.quantity}x {item.name}</span>
                                <span className="font-semibold text-gray-700">₹{(item.unitPrice || item.price || 0) * item.quantity}</span>
                              </div>
                            ))}
                          </div>

                          {order.driverName && order.driverId && (
                            <div className="flex items-center gap-1.5 text-[10px] text-gray-600 bg-yellow-50 p-1.5 rounded-md font-semibold border border-yellow-200 mt-1">
                              <Bike className="w-3.5 h-3.5 text-yellow-800 shrink-0" />
                              <span className="truncate">Rider: <strong>{order.driverName}</strong> ({order.driverPhone})</span>
                            </div>
                          )}

                          {(status === 'PENDING' || status === 'PLACED') && (
                            <div className="grid grid-cols-2 gap-2 mt-2">
                              <button
                                onClick={() => {
                                  if (window.confirm(`Reject and cancel order #${order.id}? Stock will be restored automatically.`)) {
                                    onUpdateOrderStatus(order.id, 'CANCELLED');
                                  }
                                }}
                                className="w-full py-2 bg-red-100 hover:bg-red-200 text-red-800 text-[11px] font-extrabold rounded-lg transition"
                              >
                                Reject
                              </button>
                              <button
                                onClick={() => onUpdateOrderStatus(order.id, 'CONFIRMED')}
                                className="w-full py-2 bg-green-600 hover:bg-green-700 text-white text-[11px] font-extrabold rounded-lg transition shadow-sm"
                              >
                                Accept
                              </button>
                            </div>
                          )}

                          {nextStatus && !['PENDING', 'PLACED'].includes(status) && (
                            <button
                              onClick={() => onUpdateOrderStatus(order.id, nextStatus)}
                              className="w-full py-2 mt-2 bg-gray-900 hover:bg-black text-white text-[11px] font-extrabold rounded-lg transition flex items-center justify-center gap-1 shadow-sm"
                            >
                              <span>{getActionButtonLabel(nextStatus)}</span>
                              <ArrowRight className="w-3 h-3 text-yellow-400" />
                            </button>
                          )}

                          {['PACKED', 'READY_FOR_PICKUP', 'READY'].includes(status) && (
                            <button
                              onClick={() => { setSelectedOrderId(order.id); setAssignModalOpen(true); }}
                              className="w-full py-2 bg-blue-600 hover:bg-blue-700 text-white text-[11px] font-extrabold rounded-lg transition shadow-sm"
                            >
                              Assign Rider Manually
                            </button>
                          )}
                        </div>
                      );
                    })
                  )}
                </div>
              </div>
            );
          })}
        </div>
      ) : (
        /* Delivered / Cancelled List View */
        <div className="bg-white rounded-2xl border border-gray-100 shadow-sm overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-gray-50 text-gray-500 uppercase text-[10px] font-black border-b">
              <tr>
                <th className="px-4 py-3">Order ID</th>
                <th className="px-4 py-3">Customer</th>
                <th className="px-4 py-3">Items</th>
                <th className="px-4 py-3">Payment</th>
                <th className="px-4 py-3">Total</th>
                <th className="px-4 py-3">Status</th>
                <th className="px-4 py-3 text-right">Invoice</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {(viewMode === 'COMPLETED' ? completedOrders : cancelledOrders).length === 0 ? (
                <tr><td colSpan="7" className="text-center py-8 text-gray-400 font-semibold">No orders in this list.</td></tr>
              ) : (
                (viewMode === 'COMPLETED' ? completedOrders : cancelledOrders).map((order) => (
                  <tr key={order.id} className="hover:bg-gray-50/60">
                    <td className="px-4 py-3 font-black text-gray-900">#{order.id}</td>
                    <td className="px-4 py-3">
                      <p className="font-bold text-gray-900">{order.customerName}</p>
                      <p className="text-[11px] text-gray-500 truncate max-w-[200px]">{order.address}</p>
                    </td>
                    <td className="px-4 py-3 text-gray-600">{order.items?.length || 0} item(s)</td>
                    <td className="px-4 py-3 font-bold text-gray-700">{order.paymentMethod || 'COD'}</td>
                    <td className="px-4 py-3 font-black text-green-700">₹{order.grandTotal}</td>
                    <td className="px-4 py-3">
                      <span className={`px-2 py-0.5 rounded-full text-[10px] font-black inline-flex items-center gap-1 ${viewMode === 'COMPLETED' ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'}`}>
                        {viewMode === 'COMPLETED' ? <CheckCircle2 className="w-3 h-3" /> : <XCircle className="w-3 h-3" />}
                        {getStatus(order)}
                      </span>
                      {order.cancelReason && <p className="text-[10px] text-red-500 mt-0.5">{order.cancelReason}</p>}
                    </td>
                    <td className="px-4 py-3 text-right">
                      <button
                        onClick={() => handlePrintSlip(order)}
                        className="px-2.5 py-1.5 bg-gray-100 hover:bg-gray-200 rounded-lg font-bold text-gray-700 inline-flex items-center gap-1"
                      >
                        <Printer className="w-3.5 h-3.5" /> Print
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* Manual Assign Modal */}
      {assignModalOpen && (
        <div className="fixed inset-0 bg-black/60 z-[100] flex items-center justify-center p-4 backdrop-blur-sm">
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-md overflow-hidden">
            <div className="px-6 py-4 border-b border-gray-100 flex items-center justify-between bg-gray-50/50">
              <h3 className="font-black text-lg text-gray-900">Assign Delivery Partner</h3>
              <button onClick={() => setAssignModalOpen(false)} className="p-2 hover:bg-gray-200 rounded-full transition">
                <X className="w-5 h-5 text-gray-500" />
              </button>
            </div>

            <div className="p-6 max-h-[60vh] overflow-y-auto space-y-3">
              {drivers.length === 0 ? (
                <div className="text-center py-6 text-gray-400">
                  <Bike className="w-12 h-12 mx-auto mb-2 opacity-50" />
                  <p className="font-semibold">No Delivery Partners Found</p>
                  <p className="text-sm mt-1">Add riders in the Delivery Fleet section.</p>
                </div>
              ) : (
                drivers.map(rider => {
                  const riderName = rider.name || 'Rider';
                  const isAvailable = (rider.status || 'Available') === 'Available';
                  return (
                    <div
                      key={rider.id}
                      className="flex items-center justify-between p-4 rounded-xl border border-gray-100 hover:border-blue-200 hover:bg-blue-50/30 transition cursor-pointer"
                      onClick={() => {
                        if (onAssignRider && selectedOrderId) {
                          onAssignRider(selectedOrderId, rider.id);
                        }
                        setAssignModalOpen(false);
                      }}
                    >
                      <div className="flex items-center gap-3">
                        <div className="w-10 h-10 rounded-full bg-blue-100 text-blue-700 flex items-center justify-center font-bold">
                          {riderName.charAt(0).toUpperCase()}
                        </div>
                        <div>
                          <p className="font-bold text-gray-900 text-sm">{riderName}</p>
                          <p className="text-xs text-gray-500">{rider.phone || 'No phone'} · <span className={isAvailable ? 'text-green-600 font-bold' : 'text-amber-600 font-bold'}>{rider.status || 'Available'}</span></p>
                        </div>
                      </div>
                      <div className="px-3 py-1 bg-green-100 text-green-700 text-[10px] font-black rounded-full">
                        Assign
                      </div>
                    </div>
                  );
                })
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
