import React, { useState, useEffect, useCallback } from 'react';
import {
  FileText,
  Download,
  Printer,
  RefreshCw,
  Calendar,
  IndianRupee,
  Wallet,
  CreditCard,
  Banknote,
  Receipt,
  Bike,
  Store,
  Filter
} from 'lucide-react';
import { apiClient } from '../../api/client';

export default function ReportsManager({ stores = [], currentUser }) {
  const isAdmin = currentUser?.role === 'Admin' || currentUser?.role === 'Super Admin';
  const [preset, setPreset] = useState('30d'); // today | yesterday | 7d | month | 30d | all | custom
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');
  const [selectedStoreId, setSelectedStoreId] = useState(
    isAdmin ? 'all' : (currentUser?.storeId || 'store_1')
  );
  const [paymentMethod, setPaymentMethod] = useState('ALL'); // ALL | COD | ONLINE | WALLET
  const [orderStatus, setOrderStatus] = useState('ALL'); // ALL | DELIVERED | ACTIVE | CANCELLED
  const [activeReportTab, setActiveReportTab] = useState('orders'); // orders | daily | hsn | riders
  const [loading, setLoading] = useState(true);
  const [errorMsg, setErrorMsg] = useState('');
  const [report, setReport] = useState({
    summary: {
      totalOrders: 0,
      validOrders: 0,
      deliveredOrders: 0,
      activeOrders: 0,
      cancelledOrders: 0,
      grossCollection: 0,
      deliveredCollection: 0,
      codCollection: 0,
      deliveredCodCash: 0,
      pendingCodCash: 0,
      onlineCollection: 0,
      walletCollection: 0,
      totalTaxableValue: 0,
      totalCgst: 0,
      totalSgst: 0,
      totalGst: 0,
      totalDeliveryFees: 0,
      totalDiscounts: 0,
      totalTips: 0
    },
    orders: [],
    dailyBreakdown: [],
    hsnSummary: [],
    riderSettlement: []
  });

  const buildQueryParams = useCallback(() => {
    const params = {
      paymentMethod,
      status: orderStatus
    };
    if (isAdmin && selectedStoreId && selectedStoreId !== 'all') {
      params.storeId = selectedStoreId;
    }
    if (preset === 'custom') {
      if (fromDate) params.from = fromDate;
      if (toDate) params.to = toDate;
    } else {
      params.preset = preset;
    }
    return params;
  }, [preset, fromDate, toDate, isAdmin, selectedStoreId, paymentMethod, orderStatus]);

  const loadReport = useCallback(async () => {
    setLoading(true);
    setErrorMsg('');
    try {
      const data = await apiClient.getCollectionReport(buildQueryParams());
      if (data && data.summary) {
        setReport(data);
      }
    } catch (err) {
      setErrorMsg(err.message || 'Unable to load collection report');
    } finally {
      setLoading(false);
    }
  }, [buildQueryParams]);

  useEffect(() => {
    loadReport();
  }, [loadReport]);

  const fmtInr = (val) =>
    `₹${Number(val || 0).toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

  const handleDownloadCsv = (typeOverride) => {
    const targetType = typeOverride || activeReportTab;
    apiClient.downloadCollectionCsv(targetType, buildQueryParams());
  };

  const handlePrintPdfStatement = () => {
    const s = report.summary;
    const win = window.open('', '_blank', 'width=1024,height=800');
    if (!win) return;

    const storeTitle = isAdmin
      ? (selectedStoreId === 'all'
          ? 'All Branches (Consolidated HQ)'
          : (stores.find((st) => st.id === selectedStoreId)?.name || selectedStoreId))
      : (currentUser?.shopName || stores.find((st) => st.id === currentUser?.storeId)?.name || 'Branch Store');

    let tableHtml = '';
    if (activeReportTab === 'daily') {
      tableHtml = `
        <h3>Daily Collection Summary</h3>
        <table>
          <thead>
            <tr>
              <th>Date (IST)</th><th>Orders</th><th>Delivered</th><th>Cancelled</th>
              <th>Cash (COD)</th><th>Online (UPI)</th><th>Wallet</th><th>Taxable</th><th>GST</th><th>Total Collection</th>
            </tr>
          </thead>
          <tbody>
            ${report.dailyBreakdown.map((d) => `
              <tr>
                <td>${d.date}</td><td>${d.totalOrders}</td><td>${d.deliveredOrders}</td><td>${d.cancelledOrders}</td>
                <td class="r">${fmtInr(d.cashAmount)}</td><td class="r">${fmtInr(d.onlineAmount)}</td>
                <td class="r">${fmtInr(d.walletUsed)}</td><td class="r">${fmtInr(d.taxableValue)}</td>
                <td class="r">${fmtInr(d.totalGst)}</td><td class="r"><strong>${fmtInr(d.netCollection)}</strong></td>
              </tr>`).join('')}
          </tbody>
        </table>`;
    } else if (activeReportTab === 'hsn') {
      tableHtml = `
        <h3>HSN &amp; GST Tax Slab Summary</h3>
        <table>
          <thead>
            <tr>
              <th>HSN Code</th><th>Item Sample</th><th>GST %</th><th>Qty Sold</th>
              <th>Taxable Value</th><th>CGST</th><th>SGST</th><th>Total GST</th><th>Gross Sales</th>
            </tr>
          </thead>
          <tbody>
            ${report.hsnSummary.map((h) => `
              <tr>
                <td><strong>${h.hsnCode}</strong></td><td>${h.sampleItem}</td><td>${h.gstRate}%</td><td>${h.qtySold}</td>
                <td class="r">${fmtInr(h.taxableValue)}</td><td class="r">${fmtInr(h.cgst)}</td>
                <td class="r">${fmtInr(h.sgst)}</td><td class="r">${fmtInr(h.totalTax)}</td>
                <td class="r"><strong>${fmtInr(h.grossTotal)}</strong></td>
              </tr>`).join('')}
          </tbody>
        </table>`;
    } else if (activeReportTab === 'riders') {
      tableHtml = `
        <h3>Rider COD Cash Settlement Report</h3>
        <table>
          <thead>
            <tr>
              <th>Rider Name</th><th>Phone</th><th>Delivered</th><th>COD Orders</th>
              <th>COD Cash Collected</th><th>Pending COD in Transit</th><th>Online Delivered</th><th>Tips</th>
            </tr>
          </thead>
          <tbody>
            ${report.riderSettlement.map((r) => `
              <tr>
                <td><strong>${r.driverName}</strong></td><td>${r.driverPhone || '-'}</td>
                <td>${r.deliveredOrders}</td><td>${r.codOrdersCount}</td>
                <td class="r"><strong>${fmtInr(r.codCashCollected)}</strong></td>
                <td class="r">${fmtInr(r.pendingCodWithRider)}</td>
                <td class="r">${fmtInr(r.onlineDeliveredAmount)}</td><td class="r">${fmtInr(r.tipsEarned)}</td>
              </tr>`).join('')}
          </tbody>
        </table>`;
    } else {
      tableHtml = `
        <h3>Order Collection &amp; Tax Invoice Register</h3>
        <table>
          <thead>
            <tr>
              <th>Order ID</th><th>Invoice No.</th><th>Date</th><th>Store</th><th>Customer</th>
              <th>Mode</th><th>Status</th><th>Taxable</th><th>GST</th><th>Cash</th><th>Online</th><th>Wallet</th><th>Total</th>
            </tr>
          </thead>
          <tbody>
            ${report.orders.map((o) => `
              <tr>
                <td><strong>#${o.id}</strong></td><td>${o.invoiceNumber}</td><td>${o.date}</td>
                <td>${o.storeName}</td><td>${o.customerName}</td><td>${o.paymentMethod}</td><td>${o.orderStatus}</td>
                <td class="r">${fmtInr(o.taxableValue)}</td><td class="r">${fmtInr(o.totalGst)}</td>
                <td class="r">${fmtInr(o.cashAmount)}</td><td class="r">${fmtInr(o.onlineAmount)}</td>
                <td class="r">${fmtInr(o.walletUsed)}</td><td class="r"><strong>${fmtInr(o.totalCollection)}</strong></td>
              </tr>`).join('')}
          </tbody>
        </table>`;
    }

    win.document.write(`<!DOCTYPE html>
      <html>
      <head>
        <title>Kirana Bazar Collection & GST Report</title>
        <style>
          body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Arial, sans-serif; padding: 24px; color: #111827; font-size: 11px; }
          .hdr { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 2px solid #111827; padding-bottom: 12px; margin-bottom: 16px; }
          .kpis { display: grid; grid-template-columns: repeat(5, 1fr); gap: 10px; margin-bottom: 18px; }
          .kpi { border: 1px solid #d1d5db; border-radius: 8px; padding: 10px; background: #f9fafb; }
          .kpi .lbl { font-size: 10px; color: #6b7280; text-transform: uppercase; font-weight: 700; }
          .kpi .val { font-size: 15px; font-weight: 900; margin-top: 3px; }
          table { width: 100%; border-collapse: collapse; margin-top: 8px; }
          th, td { border: 1px solid #d1d5db; padding: 6px 7px; text-align: left; font-size: 10px; }
          th { background: #f3f4f6; font-weight: 800; }
          .r { text-align: right; }
          @media print { @page { size: A4 landscape; margin: 10mm; } }
        </style>
      </head>
      <body>
        <div class="hdr">
          <div>
            <h1 style="margin:0;font-size:20px;">Kirana Bazar — Collection &amp; GST Tax Statement</h1>
            <p style="margin:4px 0 0;color:#4b5563;">Store Scope: <strong>${storeTitle}</strong> • Generated: ${new Date().toLocaleString('en-IN')}</p>
          </div>
          <div style="text-align:right;">
            <div><strong>Valid Orders:</strong> ${s.validOrders} (Delivered: ${s.deliveredOrders})</div>
            <div><strong>Cancelled Orders:</strong> ${s.cancelledOrders}</div>
          </div>
        </div>
        <div class="kpis">
          <div class="kpi"><div class="lbl">Total Collection</div><div class="val">${fmtInr(s.grossCollection)}</div></div>
          <div class="kpi"><div class="lbl">Cash (COD)</div><div class="val">${fmtInr(s.codCollection)}</div></div>
          <div class="kpi"><div class="lbl">Online (UPI/Card)</div><div class="val">${fmtInr(s.onlineCollection)}</div></div>
          <div class="kpi"><div class="lbl">Wallet Redeemed</div><div class="val">${fmtInr(s.walletCollection)}</div></div>
          <div class="kpi"><div class="lbl">Total GST (CGST+SGST)</div><div class="val">${fmtInr(s.totalGst)}</div></div>
        </div>
        ${tableHtml}
        <script>window.onload = () => setTimeout(() => window.print(), 250);</script>
      </body>
      </html>`);
    win.document.close();
  };

  const s = report.summary;

  return (
    <div className="space-y-6">
      {/* Page Title & Export Actions */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-gray-900 tracking-tight">
            Reports, Collection &amp; GST Ledger
          </h1>
          <p className="text-xs text-gray-500">
            Track daily cash/UPI/wallet collections, download Excel/CSV ledgers, inspect HSN GST breakup, and print Blinkit-format Tax Invoices
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <button
            onClick={loadReport}
            disabled={loading}
            className="px-3.5 py-2 bg-white hover:bg-gray-50 text-gray-700 border border-gray-200 rounded-xl text-xs font-extrabold flex items-center gap-1.5 shadow-sm transition"
          >
            <RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin' : ''}`} />
            <span>Refresh</span>
          </button>

          <button
            onClick={() => handleDownloadCsv(activeReportTab)}
            className="px-4 py-2 bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl text-xs font-extrabold flex items-center gap-1.5 shadow-md shadow-emerald-600/20 transition"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Download CSV / Excel</span>
          </button>

          <button
            onClick={handlePrintPdfStatement}
            className="px-4 py-2 bg-slate-900 hover:bg-slate-800 text-white rounded-xl text-xs font-extrabold flex items-center gap-1.5 shadow-md transition"
          >
            <Printer className="w-3.5 h-3.5 text-amber-400" />
            <span>Print / Save PDF Report</span>
          </button>
        </div>
      </div>

      {/* Date Presets & Multi-Filter Control Card */}
      <div className="bg-white rounded-2xl p-4 border border-gray-100 shadow-sm space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-1.5">
            <span className="text-[11px] font-extrabold text-gray-500 uppercase mr-1 flex items-center gap-1">
              <Calendar className="w-3.5 h-3.5 text-amber-500" /> Period:
            </span>
            {[
              { id: 'today', label: 'Today' },
              { id: 'yesterday', label: 'Yesterday' },
              { id: '7d', label: 'Last 7 Days' },
              { id: 'month', label: 'This Month' },
              { id: '30d', label: 'Last 30 Days' },
              { id: 'all', label: 'All Time' },
              { id: 'custom', label: 'Custom Dates' }
            ].map((p) => (
              <button
                key={p.id}
                onClick={() => setPreset(p.id)}
                className={`px-3 py-1.5 rounded-lg text-xs font-extrabold transition ${
                  preset === p.id
                    ? 'bg-amber-500 text-slate-950 shadow-sm'
                    : 'bg-gray-100 text-gray-600 hover:bg-gray-200'
                }`}
              >
                {p.label}
              </button>
            ))}
          </div>

          {preset === 'custom' && (
            <div className="flex flex-wrap items-center gap-2 text-xs">
              <input
                type="date"
                value={fromDate}
                onChange={(e) => setFromDate(e.target.value)}
                className="px-2.5 py-1.5 bg-gray-50 border border-gray-200 rounded-lg font-semibold"
              />
              <span className="text-gray-400 font-bold">to</span>
              <input
                type="date"
                value={toDate}
                onChange={(e) => setToDate(e.target.value)}
                className="px-2.5 py-1.5 bg-gray-50 border border-gray-200 rounded-lg font-semibold"
              />
            </div>
          )}
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 pt-2 border-t border-gray-100 text-xs">
          {isAdmin ? (
            <div>
              <label className="text-[10px] font-extrabold uppercase text-gray-400 block mb-1">
                Store Branch Scope
              </label>
              <select
                value={selectedStoreId}
                onChange={(e) => setSelectedStoreId(e.target.value)}
                className="w-full px-3 py-2 bg-gray-50 border border-gray-200 rounded-xl font-bold text-gray-800 outline-none focus:border-emerald-600"
              >
                <option value="all">All Store Branches (Consolidated)</option>
                {stores.map((st) => (
                  <option key={st.id} value={st.id}>
                    {st.name} ({st.id})
                  </option>
                ))}
              </select>
            </div>
          ) : (
            <div>
              <label className="text-[10px] font-extrabold uppercase text-gray-400 block mb-1">
                Branch Context
              </label>
              <div className="px-3 py-2 bg-amber-50 border border-amber-200 rounded-xl font-extrabold text-amber-900 flex items-center gap-1.5">
                <Store className="w-3.5 h-3.5 text-amber-600" />
                <span>{currentUser?.shopName || currentUser?.name || 'My Branch Store'}</span>
              </div>
            </div>
          )}

          <div>
            <label className="text-[10px] font-extrabold uppercase text-gray-400 block mb-1">
              Payment Collection Mode
            </label>
            <select
              value={paymentMethod}
              onChange={(e) => setPaymentMethod(e.target.value)}
              className="w-full px-3 py-2 bg-gray-50 border border-gray-200 rounded-xl font-bold text-gray-800 outline-none focus:border-emerald-600"
            >
              <option value="ALL">All Payment Modes (Cash + UPI + Wallet)</option>
              <option value="COD">Cash on Delivery (COD Only)</option>
              <option value="ONLINE">Online / UPI / Card Only</option>
              <option value="WALLET">Kirana Cash Wallet Orders</option>
            </select>
          </div>

          <div>
            <label className="text-[10px] font-extrabold uppercase text-gray-400 block mb-1">
              Order Status Filter
            </label>
            <select
              value={orderStatus}
              onChange={(e) => setOrderStatus(e.target.value)}
              className="w-full px-3 py-2 bg-gray-50 border border-gray-200 rounded-xl font-bold text-gray-800 outline-none focus:border-emerald-600"
            >
              <option value="ALL">All Orders (Delivered + Active + Cancelled)</option>
              <option value="DELIVERED">Delivered &amp; Settled Only</option>
              <option value="ACTIVE">Active / Out for Delivery</option>
              <option value="CANCELLED">Cancelled Orders</option>
            </select>
          </div>
        </div>
      </div>

      {errorMsg && (
        <div className="p-3 bg-red-50 border border-red-200 text-red-700 rounded-xl text-xs font-bold">
          {errorMsg}
        </div>
      )}

      {/* 6 Collection & Tax KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6 gap-3.5">
        <div className="bg-gradient-to-br from-emerald-600 to-emerald-700 text-white p-4 rounded-2xl shadow-md">
          <div className="flex items-center justify-between">
            <span className="text-[10px] font-extrabold uppercase tracking-wider text-emerald-100">
              Total Collection
            </span>
            <IndianRupee className="w-4 h-4 text-emerald-200" />
          </div>
          <div className="text-xl font-black mt-1.5">{fmtInr(s.grossCollection)}</div>
          <div className="text-[11px] text-emerald-100 mt-1 font-semibold">
            {s.validOrders} valid • Settled: {fmtInr(s.deliveredCollection)}
          </div>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-gray-100 shadow-sm">
          <div className="flex items-center justify-between">
            <span className="text-[10px] font-extrabold uppercase tracking-wider text-gray-400">
              Cash (COD) Collection
            </span>
            <Banknote className="w-4 h-4 text-amber-600" />
          </div>
          <div className="text-xl font-black text-gray-900 mt-1.5">{fmtInr(s.codCollection)}</div>
          <div className="text-[11px] text-gray-500 mt-1 font-semibold">
            Received: <span className="text-emerald-700 font-bold">{fmtInr(s.deliveredCodCash)}</span> • Transit: {fmtInr(s.pendingCodCash)}
          </div>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-gray-100 shadow-sm">
          <div className="flex items-center justify-between">
            <span className="text-[10px] font-extrabold uppercase tracking-wider text-gray-400">
              Online / UPI Paid
            </span>
            <CreditCard className="w-4 h-4 text-blue-600" />
          </div>
          <div className="text-xl font-black text-gray-900 mt-1.5">{fmtInr(s.onlineCollection)}</div>
          <div className="text-[11px] text-gray-500 mt-1 font-semibold">
            UPI &amp; Digital Prepaid
          </div>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-gray-100 shadow-sm">
          <div className="flex items-center justify-between">
            <span className="text-[10px] font-extrabold uppercase tracking-wider text-gray-400">
              Wallet Redeemed
            </span>
            <Wallet className="w-4 h-4 text-purple-600" />
          </div>
          <div className="text-xl font-black text-gray-900 mt-1.5">{fmtInr(s.walletCollection)}</div>
          <div className="text-[11px] text-gray-500 mt-1 font-semibold">
            Kirana Cash Split / Full
          </div>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-gray-100 shadow-sm">
          <div className="flex items-center justify-between">
            <span className="text-[10px] font-extrabold uppercase tracking-wider text-gray-400">
              Total GST Collected
            </span>
            <Receipt className="w-4 h-4 text-emerald-700" />
          </div>
          <div className="text-xl font-black text-gray-900 mt-1.5">{fmtInr(s.totalGst)}</div>
          <div className="text-[10.5px] text-gray-500 mt-1 font-semibold">
            CGST {fmtInr(s.totalCgst)} + SGST {fmtInr(s.totalSgst)}
          </div>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-gray-100 shadow-sm">
          <div className="flex items-center justify-between">
            <span className="text-[10px] font-extrabold uppercase tracking-wider text-gray-400">
              Taxable &amp; Charges
            </span>
            <Filter className="w-4 h-4 text-slate-600" />
          </div>
          <div className="text-xl font-black text-gray-900 mt-1.5">{fmtInr(s.totalTaxableValue)}</div>
          <div className="text-[10.5px] text-gray-500 mt-1 font-semibold">
            Deliv: {fmtInr(s.totalDeliveryFees)} • Disc: -{fmtInr(s.totalDiscounts)}
          </div>
        </div>
      </div>

      {/* Sub-Report Navigation Tabs */}
      <div className="bg-white rounded-2xl border border-gray-100 shadow-sm overflow-hidden">
        <div className="px-4 py-3 border-b border-gray-100 bg-gray-50/70 flex flex-wrap items-center justify-between gap-2">
          <div className="flex flex-wrap items-center gap-1.5">
            {[
              { id: 'orders', label: `Invoice & Collection Register (${report.orders.length})`, icon: FileText },
              { id: 'daily', label: `Daily Collection Summary (${report.dailyBreakdown.length})`, icon: Calendar },
              { id: 'hsn', label: `HSN & GST Tax Summary (${report.hsnSummary.length})`, icon: Receipt },
              { id: 'riders', label: `Rider COD Cash Settlement (${report.riderSettlement.length})`, icon: Bike }
            ].map((tab) => {
              const Icon = tab.icon;
              const active = activeReportTab === tab.id;
              return (
                <button
                  key={tab.id}
                  onClick={() => setActiveReportTab(tab.id)}
                  className={`px-3.5 py-2 rounded-xl text-xs font-extrabold flex items-center gap-1.5 transition ${
                    active
                      ? 'bg-slate-900 text-white shadow-sm'
                      : 'bg-white text-gray-600 hover:bg-gray-100 border border-gray-200'
                  }`}
                >
                  <Icon className={`w-3.5 h-3.5 ${active ? 'text-amber-400' : 'text-gray-400'}`} />
                  <span>{tab.label}</span>
                </button>
              );
            })}
          </div>

          <button
            onClick={() => handleDownloadCsv(activeReportTab)}
            className="text-xs font-extrabold text-emerald-700 hover:text-emerald-800 bg-emerald-50 hover:bg-emerald-100 border border-emerald-200 px-3 py-1.5 rounded-xl flex items-center gap-1 transition"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export Active Tab (.CSV)</span>
          </button>
        </div>

        {/* Tab 1: Order & Tax Invoice Collection Register */}
        {activeReportTab === 'orders' && (
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left">
              <thead className="bg-gray-50 text-gray-500 uppercase text-[10px] font-black border-b">
                <tr>
                  <th className="p-3.5">Order / Date</th>
                  <th className="p-3.5">Invoice Number</th>
                  {isAdmin && <th className="p-3.5">Branch</th>}
                  <th className="p-3.5">Customer</th>
                  <th className="p-3.5">Status</th>
                  <th className="p-3.5 text-right">Taxable</th>
                  <th className="p-3.5 text-right">GST (C+S)</th>
                  <th className="p-3.5 text-right">Cash (COD)</th>
                  <th className="p-3.5 text-right">Online</th>
                  <th className="p-3.5 text-right">Wallet</th>
                  <th className="p-3.5 text-right">Total</th>
                  <th className="p-3.5 text-right">Blinkit Invoice</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {report.orders.length === 0 ? (
                  <tr>
                    <td colSpan={isAdmin ? 12 : 11} className="p-10 text-center text-gray-400 font-semibold">
                      {loading ? 'Loading collection records...' : 'No orders found for the selected filter period.'}
                    </td>
                  </tr>
                ) : (
                  report.orders.map((o) => {
                    const isCancelled = ['CANCELLED', 'REJECTED'].includes(o.orderStatus);
                    const isDelivered = o.orderStatus === 'DELIVERED';
                    return (
                      <tr key={o.id} className="hover:bg-gray-50/70">
                        <td className="p-3.5">
                          <div className="font-black text-gray-900">#{o.id}</div>
                          <div className="text-[10px] text-gray-400">{o.date} • {o.itemsCount} qty</div>
                        </td>
                        <td className="p-3.5 font-mono text-[11px] font-bold text-emerald-800">
                          {isCancelled ? '-' : o.invoiceNumber}
                        </td>
                        {isAdmin && (
                          <td className="p-3.5 font-semibold text-gray-700">{o.storeName}</td>
                        )}
                        <td className="p-3.5">
                          <div className="font-bold text-gray-900">{o.customerName}</div>
                          <div className="text-[10px] text-gray-400 truncate max-w-[160px]" title={o.address}>
                            {o.customerPhone} • {o.address}
                          </div>
                        </td>
                        <td className="p-3.5">
                          <span
                            className={`px-2 py-0.5 rounded-full text-[10px] font-black ${
                              isDelivered
                                ? 'bg-emerald-100 text-emerald-800'
                                : isCancelled
                                  ? 'bg-red-100 text-red-700'
                                  : 'bg-amber-100 text-amber-800'
                            }`}
                          >
                            {o.orderStatus}
                          </span>
                        </td>
                        <td className="p-3.5 text-right font-medium text-gray-700">{fmtInr(o.taxableValue)}</td>
                        <td className="p-3.5 text-right font-semibold text-gray-700">{fmtInr(o.totalGst)}</td>
                        <td className="p-3.5 text-right font-bold text-amber-700">{fmtInr(o.cashAmount)}</td>
                        <td className="p-3.5 text-right font-bold text-blue-700">{fmtInr(o.onlineAmount)}</td>
                        <td className="p-3.5 text-right font-bold text-purple-700">{fmtInr(o.walletUsed)}</td>
                        <td className="p-3.5 text-right font-black text-gray-900">{fmtInr(o.totalCollection)}</td>
                        <td className="p-3.5 text-right">
                          {!isCancelled ? (
                            <div className="inline-flex items-center gap-1">
                              <button
                                onClick={() => apiClient.openOrderInvoiceWindow(o.id, { autoPrint: false })}
                                className="px-2.5 py-1 bg-emerald-50 hover:bg-emerald-100 text-emerald-800 border border-emerald-200 rounded-lg font-extrabold text-[11px] inline-flex items-center gap-1"
                                title="View / Download Blinkit Tax Invoice"
                              >
                                <FileText className="w-3 h-3" /> View
                              </button>
                              <button
                                onClick={() => apiClient.openOrderInvoiceWindow(o.id, { autoPrint: true })}
                                className="p-1.5 bg-gray-100 hover:bg-gray-200 text-gray-700 rounded-lg"
                                title="Print Tax Invoice"
                              >
                                <Printer className="w-3.5 h-3.5" />
                              </button>
                            </div>
                          ) : (
                            <span className="text-[10px] text-gray-400">N/A</span>
                          )}
                        </td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>
          </div>
        )}

        {/* Tab 2: Daily Collection Breakdown */}
        {activeReportTab === 'daily' && (
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left">
              <thead className="bg-gray-50 text-gray-500 uppercase text-[10px] font-black border-b">
                <tr>
                  <th className="p-3.5">Date (IST)</th>
                  <th className="p-3.5 text-center">Total Orders</th>
                  <th className="p-3.5 text-center">Delivered</th>
                  <th className="p-3.5 text-center">Cancelled</th>
                  <th className="p-3.5 text-right">Cash (COD)</th>
                  <th className="p-3.5 text-right">Online (UPI/Card)</th>
                  <th className="p-3.5 text-right">Wallet Redeemed</th>
                  <th className="p-3.5 text-right">Taxable Value</th>
                  <th className="p-3.5 text-right">GST Collected</th>
                  <th className="p-3.5 text-right">Net Collection</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {report.dailyBreakdown.length === 0 ? (
                  <tr>
                    <td colSpan="10" className="p-10 text-center text-gray-400 font-semibold">
                      No daily collection records for this period.
                    </td>
                  </tr>
                ) : (
                  report.dailyBreakdown.map((d) => (
                    <tr key={d.date} className="hover:bg-gray-50/70">
                      <td className="p-3.5 font-black text-gray-900">{d.date}</td>
                      <td className="p-3.5 text-center font-bold">{d.totalOrders}</td>
                      <td className="p-3.5 text-center font-bold text-emerald-700">{d.deliveredOrders}</td>
                      <td className="p-3.5 text-center font-bold text-red-600">{d.cancelledOrders}</td>
                      <td className="p-3.5 text-right font-bold text-amber-700">{fmtInr(d.cashAmount)}</td>
                      <td className="p-3.5 text-right font-bold text-blue-700">{fmtInr(d.onlineAmount)}</td>
                      <td className="p-3.5 text-right font-bold text-purple-700">{fmtInr(d.walletUsed)}</td>
                      <td className="p-3.5 text-right text-gray-700">{fmtInr(d.taxableValue)}</td>
                      <td className="p-3.5 text-right font-semibold text-emerald-800">{fmtInr(d.totalGst)}</td>
                      <td className="p-3.5 text-right font-black text-gray-900">{fmtInr(d.netCollection)}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        )}

        {/* Tab 3: HSN & GST Tax Slab Summary */}
        {activeReportTab === 'hsn' && (
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left">
              <thead className="bg-gray-50 text-gray-500 uppercase text-[10px] font-black border-b">
                <tr>
                  <th className="p-3.5">HSN Code</th>
                  <th className="p-3.5">Representative Item</th>
                  <th className="p-3.5 text-center">GST Slab</th>
                  <th className="p-3.5 text-center">Units Sold</th>
                  <th className="p-3.5 text-right">Taxable Value</th>
                  <th className="p-3.5 text-right">CGST (INR)</th>
                  <th className="p-3.5 text-right">SGST (INR)</th>
                  <th className="p-3.5 text-right">Total Tax</th>
                  <th className="p-3.5 text-right">Gross Invoice Value</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {report.hsnSummary.length === 0 ? (
                  <tr>
                    <td colSpan="9" className="p-10 text-center text-gray-400 font-semibold">
                      No HSN / GST sales data in this period.
                    </td>
                  </tr>
                ) : (
                  report.hsnSummary.map((h) => (
                    <tr key={`${h.hsnCode}_${h.gstRate}`} className="hover:bg-gray-50/70">
                      <td className="p-3.5 font-mono font-black text-slate-900">{h.hsnCode}</td>
                      <td className="p-3.5 font-semibold text-gray-700">{h.sampleItem}</td>
                      <td className="p-3.5 text-center">
                        <span className="px-2 py-0.5 rounded bg-emerald-50 text-emerald-800 border border-emerald-200 font-extrabold text-[10.5px]">
                          {h.gstRate}% ({(h.gstRate / 2).toFixed(1)}% + {(h.gstRate / 2).toFixed(1)}%)
                        </span>
                      </td>
                      <td className="p-3.5 text-center font-bold">{h.qtySold}</td>
                      <td className="p-3.5 text-right font-medium text-gray-700">{fmtInr(h.taxableValue)}</td>
                      <td className="p-3.5 text-right text-gray-700">{fmtInr(h.cgst)}</td>
                      <td className="p-3.5 text-right text-gray-700">{fmtInr(h.sgst)}</td>
                      <td className="p-3.5 text-right font-bold text-emerald-700">{fmtInr(h.totalTax)}</td>
                      <td className="p-3.5 text-right font-black text-gray-900">{fmtInr(h.grossTotal)}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        )}

        {/* Tab 4: Rider COD Cash Settlement */}
        {activeReportTab === 'riders' && (
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left">
              <thead className="bg-gray-50 text-gray-500 uppercase text-[10px] font-black border-b">
                <tr>
                  <th className="p-3.5">Delivery Partner</th>
                  <th className="p-3.5 text-center">Assigned</th>
                  <th className="p-3.5 text-center">Delivered</th>
                  <th className="p-3.5 text-center">COD Deliveries</th>
                  <th className="p-3.5 text-right">COD Cash Collected (To Settle)</th>
                  <th className="p-3.5 text-right">Pending COD in Transit</th>
                  <th className="p-3.5 text-right">Online Orders Delivered</th>
                  <th className="p-3.5 text-right">Rider Tips</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {report.riderSettlement.length === 0 ? (
                  <tr>
                    <td colSpan="8" className="p-10 text-center text-gray-400 font-semibold">
                      No rider deliveries recorded in this period.
                    </td>
                  </tr>
                ) : (
                  report.riderSettlement.map((r) => (
                    <tr key={r.driverId} className="hover:bg-gray-50/70">
                      <td className="p-3.5">
                        <div className="font-black text-gray-900">{r.driverName}</div>
                        <div className="text-[10.5px] text-gray-400">{r.driverPhone || 'Delivery Partner'}</div>
                      </td>
                      <td className="p-3.5 text-center font-bold">{r.assignedOrders}</td>
                      <td className="p-3.5 text-center font-bold text-emerald-700">{r.deliveredOrders}</td>
                      <td className="p-3.5 text-center font-bold text-amber-800">{r.codOrdersCount}</td>
                      <td className="p-3.5 text-right font-black text-amber-700 text-sm">{fmtInr(r.codCashCollected)}</td>
                      <td className="p-3.5 text-right font-semibold text-gray-600">{fmtInr(r.pendingCodWithRider)}</td>
                      <td className="p-3.5 text-right font-semibold text-blue-700">{fmtInr(r.onlineDeliveredAmount)}</td>
                      <td className="p-3.5 text-right font-semibold text-emerald-700">{fmtInr(r.tipsEarned)}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
