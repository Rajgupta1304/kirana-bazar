import React, { useState } from 'react';
import { ShoppingBag, ArrowRight, CheckCircle2, Clock, Bike, Store, X, Search, Printer, XCircle, FileText, Download } from 'lucide-react';
import { apiClient } from '../../api/client';

export default function OrderFulfillment({ orders, onUpdateOrderStatus, onAssignRider, onRefresh, currentUser, drivers = [] }) {
  const [assignModalOpen, setAssignModalOpen] = useState(false);
  const [selectedOrderId, setSelectedOrderId] = useState(null);
  const [viewMode, setViewMode] = useState('ACTIVE'); // ACTIVE | COMPLETED | CANCELLED
  const [searchTerm, setSearchTerm] = useState('');
  const [generatingInvoiceId, setGeneratingInvoiceId] = useState(null);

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

  const handleGenerateAndOpenBlinkitInvoice = async (order, { autoPrint = true, handoverToRider = false } = {}) => {
    try {
      setGeneratingInvoiceId(order.id);
      await apiClient.generateOrderInvoice(order.id, handoverToRider || Boolean(order.handoverWithInvoice) || true);
      apiClient.openOrderInvoiceWindow(order.id, { autoPrint });
      if (handoverToRider && getStatus(order) === 'ASSIGNED_TO_RIDER') {
        await onUpdateOrderStatus(order.id, 'PICKED_UP');
      } else {
        onRefresh?.();
      }
    } catch (err) {
      // Fallback: open invoice view directly
      apiClient.openOrderInvoiceWindow(order.id, { autoPrint });
    } finally {
      setGeneratingInvoiceId(null);
    }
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
                                onClick={() => handleGenerateAndOpenBlinkitInvoice(order, { autoPrint: true })}
                                className="p-1 text-emerald-700 hover:bg-emerald-50 rounded"
                                title="Generate & Print Blinkit Tax Invoice"
                              >
                                <Printer className="w-3.5 h-3.5" />
                              </button>
                            </div>
                          </div>

                          <div className="space-y-0.5 text-[11px]">
                            <p className="font-bold text-gray-900">{order.customerName} <span className="text-[10px] font-semibold text-gray-400">({order.paymentMethod || 'COD'})</span></p>
                            <p className="text-gray-500 line-clamp-2" title={order.address}>{order.address}</p>
                            {order.invoiceNumber ? (
                              <div className="inline-flex items-center gap-1 px-1.5 py-0.5 rounded bg-emerald-50 text-emerald-800 border border-emerald-200 text-[10px] font-bold mt-1">
                                <FileText className="w-3 h-3 text-emerald-600" />
                                <span>Tax Inv: {order.invoiceNumber}</span>
                              </div>
                            ) : null}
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

                          {/* Blinkit Tax Invoice Generation & Rider Pickup Handover Controls */}
                          <div className="pt-1 space-y-1.5">
                            <button
                              onClick={() => handleGenerateAndOpenBlinkitInvoice(order, { autoPrint: true })}
                              disabled={generatingInvoiceId === order.id}
                              className="w-full py-1.5 px-2.5 bg-emerald-50 hover:bg-emerald-100 text-emerald-900 border border-emerald-300 text-[11px] font-extrabold rounded-lg transition flex items-center justify-center gap-1.5"
                            >
                              <FileText className="w-3.5 h-3.5 text-emerald-700" />
                              <span>
                                {generatingInvoiceId === order.id
                                  ? 'Generating Tax Invoice...'
                                  : order.invoiceNumber
                                    ? 'Print / Give Blinkit Tax Invoice'
                                    : 'Generate Blinkit Tax Invoice'}
                              </span>
                            </button>

                            {status === 'ASSIGNED_TO_RIDER' && (
                              <button
                                onClick={() => handleGenerateAndOpenBlinkitInvoice(order, { autoPrint: true, handoverToRider: true })}
                                className="w-full py-2 px-2.5 bg-amber-500 hover:bg-amber-600 text-slate-950 text-[11px] font-black rounded-lg transition flex items-center justify-center gap-1.5 shadow-sm"
                                title="Generate Tax Invoice for Customer & Handover Package to Rider"
                              >
                                <Printer className="w-3.5 h-3.5" />
                                <span>Print Invoice &amp; Handover to Rider</span>
                              </button>
                            )}
                          </div>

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
                <th className="px-4 py-3">Invoice No.</th>
                <th className="px-4 py-3">Customer &amp; Address</th>
                <th className="px-4 py-3">Items</th>
                <th className="px-4 py-3">Payment</th>
                <th className="px-4 py-3">Total</th>
                <th className="px-4 py-3">Status</th>
                <th className="px-4 py-3 text-right">Tax Invoice</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {(viewMode === 'COMPLETED' ? completedOrders : cancelledOrders).length === 0 ? (
                <tr><td colSpan="8" className="text-center py-8 text-gray-400 font-semibold">No orders in this list.</td></tr>
              ) : (
                (viewMode === 'COMPLETED' ? completedOrders : cancelledOrders).map((order) => (
                  <tr key={order.id} className="hover:bg-gray-50/60">
                    <td className="px-4 py-3 font-black text-gray-900">#{order.id}</td>
                    <td className="px-4 py-3 font-mono text-[11px] text-emerald-800 font-bold">
                      {order.invoiceNumber || (viewMode === 'COMPLETED' ? 'Auto-Ready' : '-')}
                    </td>
                    <td className="px-4 py-3">
                      <p className="font-bold text-gray-900">{order.customerName}</p>
                      <p className="text-[11px] text-gray-500 truncate max-w-[220px]" title={order.address}>{order.address}</p>
                    </td>
                    <td className="px-4 py-3 text-gray-600">{order.items?.length || 0} item(s)</td>
                    <td className="px-4 py-3 font-bold text-gray-700">
                      {order.paymentMethod || 'COD'}
                      {order.walletUsed > 0 && <span className="block text-[10px] text-emerald-700">+₹{order.walletUsed} Wallet</span>}
                    </td>
                    <td className="px-4 py-3 font-black text-green-700">₹{order.grandTotal}</td>
                    <td className="px-4 py-3">
                      <span className={`px-2 py-0.5 rounded-full text-[10px] font-black inline-flex items-center gap-1 ${viewMode === 'COMPLETED' ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'}`}>
                        {viewMode === 'COMPLETED' ? <CheckCircle2 className="w-3 h-3" /> : <XCircle className="w-3 h-3" />}
                        {getStatus(order)}
                      </span>
                      {order.cancelReason && <p className="text-[10px] text-red-500 mt-0.5">{order.cancelReason}</p>}
                    </td>
                    <td className="px-4 py-3 text-right">
                      {viewMode === 'COMPLETED' ? (
                        <div className="inline-flex items-center gap-1.5">
                          <button
                            onClick={() => apiClient.openOrderInvoiceWindow(order.id, { autoPrint: false })}
                            className="px-2.5 py-1.5 bg-emerald-50 hover:bg-emerald-100 text-emerald-800 border border-emerald-200 rounded-lg font-bold inline-flex items-center gap-1"
                            title="View / Download Blinkit Tax Invoice"
                          >
                            <Download className="w-3.5 h-3.5" /> View PDF
                          </button>
                          <button
                            onClick={() => handleGenerateAndOpenBlinkitInvoice(order, { autoPrint: true })}
                            className="px-2.5 py-1.5 bg-gray-100 hover:bg-gray-200 rounded-lg font-bold text-gray-700 inline-flex items-center gap-1"
                          >
                            <Printer className="w-3.5 h-3.5" /> Print
                          </button>
                        </div>
                      ) : (
                        <span className="text-gray-400 text-[11px]">Cancelled</span>
                      )}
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
