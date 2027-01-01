import express from 'express';
import Order from '../models/Order.js';
import Product from '../models/Product.js';
import User from '../models/User.js';
import Store from '../models/Store.js';
import StoreInventory from '../models/StoreInventory.js';
import StoreStaff from '../models/StoreStaff.js';
import DeliveryTask from '../models/DeliveryTask.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware, requireShopkeeper } from '../middleware/authMiddleware.js';
import { buildInvoicePayload } from '../utils/invoiceGenerator.js';

const router = express.Router();

// GET /api/analytics (Admin & Shopkeeper only; excludes cancelled/rejected from revenue; uses IST for Today)
router.get('/', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const isShopkeeper = ['Shopkeeper', 'Store Manager'].includes(req.user.role);
    const targetStoreId = isShopkeeper
      ? (req.user.storeId || req.query.storeId || null)
      : ((req.query.storeId && req.query.storeId !== 'all') ? req.query.storeId : (req.query.shopkeeperId || null));
    if (isMongoConnected) {
      const toIstDateKey = (dVal) => {
        if (!dVal) return '';
        const d = new Date(dVal);
        if (isNaN(d.getTime())) return '';
        return d.toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });
      };
      const todayIstKey = toIstDateKey(new Date());
      const isDateToday = (dVal) => toIstDateKey(dVal) === todayIstKey;
      const getStatus = (o) => (o.orderStatus || o.status || '').toUpperCase();
      const isValidRevenueOrder = (o) => !['CANCELLED', 'REJECTED'].includes(getStatus(o));
      const isActiveStatus = (o) => ['PLACED', 'PENDING', 'ACCEPTED', 'CONFIRMED', 'PICKING', 'PREPARING', 'PACKED', 'READY_FOR_PICKUP', 'ASSIGNED_TO_RIDER', 'PICKED_UP', 'OUT_FOR_DELIVERY'].includes(getStatus(o));

      // Aggregations based on store context
      let orderQuery = targetStoreId ? { $or: [{ storeId: targetStoreId }, { shopkeeperId: targetStoreId }] } : {};
      const orders = await Order.find(orderQuery).lean();
      
      const todaysOrders = orders.filter(o => isDateToday(o.createdAt));
      const todaysRevenue = todaysOrders.filter(isValidRevenueOrder).reduce((sum, o) => sum + (Number(o.grandTotal) || Number(o.totalAmount) || 0), 0);
      const totalLifetimeSales = orders.filter(isValidRevenueOrder).reduce((sum, o) => sum + (Number(o.grandTotal) || Number(o.totalAmount) || 0), 0);
      
      const pendingOrders = orders.filter(isActiveStatus).length;
      const cancelledOrders = orders.filter(o => ['CANCELLED', 'REJECTED'].includes(getStatus(o))).length;
      
      // Stock
      let lowStockCount = 0;
      if (targetStoreId) {
        lowStockCount = await StoreInventory.countDocuments({ storeId: targetStoreId, stock: { $lte: 10 } });
      } else {
        lowStockCount = await StoreInventory.countDocuments({ stock: { $lte: 10 } });
      }

      // Users and Stores (Super Admin Metrics)
      let totalCustomers = 0;
      let totalStores = 0;
      let totalStoreManagers = 0;
      let totalDeliveryPartners = 0;
      let activeDeliveries = 0;

      if (!targetStoreId) {
        totalCustomers = await User.countDocuments({ role: 'Customer' });
        totalStores = await Store.countDocuments({});
        totalStoreManagers = await User.countDocuments({ role: 'Shopkeeper' });
        totalDeliveryPartners = await User.countDocuments({ role: 'Delivery Partner' });
        activeDeliveries = await DeliveryTask.countDocuments({ status: { $in: ['ACCEPTED', 'ARRIVED_AT_STORE', 'PICKED_UP', 'OUT_FOR_DELIVERY'] } });
      }

      // Compute Branch-wise Breakdown for All Stores
      const stores = await Store.find().sort({ createdAt: 1 });
      const allOrders = targetStoreId ? await Order.find({}) : orders;
      const storeStaffUsers = await User.find({ role: { $in: ['Shopkeeper', 'Store Manager'] } });

      const branchBreakdown = await Promise.all(stores.map(async (st) => {
        const storeOrders = allOrders.filter(o => o.storeId === st.id || o.shopkeeperId === st.id || o.shopkeeperId === st.managerId);
        const storeTodaysOrders = storeOrders.filter(o => isDateToday(o.createdAt));
        const storeTodaysRevenue = storeTodaysOrders.filter(isValidRevenueOrder).reduce((sum, o) => sum + (Number(o.grandTotal) || Number(o.totalAmount) || 0), 0);
        const storeRevenue = storeOrders.filter(isValidRevenueOrder).reduce((sum, o) => sum + (Number(o.grandTotal) || Number(o.totalAmount) || 0), 0);
        const storePending = storeOrders.filter(isActiveStatus).length;
        const storeDelivered = storeOrders.filter(o => getStatus(o) === 'DELIVERED').length;
        const storeLowStock = await StoreInventory.countDocuments({ storeId: st.id, stock: { $lte: 10 } });
        const storeTotalProducts = await StoreInventory.countDocuments({ storeId: st.id });
        const manager = storeStaffUsers.find(u => u.id === st.managerId || u.storeId === st.id);

        return {
          id: st.id,
          name: st.name,
          address: st.address?.line1 || st.address || 'Local Market',
          active: st.active !== false,
          managerId: st.managerId,
          managerName: manager?.name || 'Assigned Manager',
          managerPhone: manager?.phone || '',
          managerEmail: manager?.email || '',
          totalOrders: storeOrders.length,
          todaysOrders: storeTodaysOrders.length,
          todaysRevenue: storeTodaysRevenue,
          totalRevenue: storeRevenue,
          pendingOrders: storePending,
          deliveredOrders: storeDelivered,
          lowStockCount: storeLowStock,
          totalProducts: storeTotalProducts
        };
      }));

      return res.json({
        totalCustomers,
        totalStores,
        totalStoreManagers,
        totalDeliveryPartners,
        todaysOrders: todaysOrders.length,
        todaysRevenue,
        pendingOrders,
        cancelledOrders,
        activeDeliveries,
        lowStockCount,
        totalSales: totalLifetimeSales,
        totalOrders: orders.length,
        activeOrders: pendingOrders,
        branchBreakdown
      });
    } else {
      return res.json({
        totalCustomers: 0,
        totalStores: 0,
        totalStoreManagers: 0,
        totalDeliveryPartners: 0,
        todaysOrders: 0,
        todaysRevenue: 0,
        pendingOrders: 0,
        cancelledOrders: 0,
        activeDeliveries: 0,
        lowStockCount: 0,
        // Legacy compat
        totalSales: 0,
        totalOrders: 0,
        activeOrders: 0,
        branchBreakdown: []
      });
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

const round2 = (n) => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

function toIstDateKey(dVal) {
  if (!dVal) return '';
  const d = new Date(dVal);
  if (isNaN(d.getTime())) return '';
  return d.toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });
}

function resolveDateRangeKeys(query = {}) {
  const todayStr = toIstDateKey(new Date());
  const [y, m, day] = todayStr.split('-').map(Number);
  const shiftDays = (delta) => {
    const dt = new Date(Date.UTC(y, m - 1, day + delta));
    return dt.toISOString().slice(0, 10);
  };

  let fromKey = typeof query.from === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(query.from) ? query.from : '';
  let toKey = typeof query.to === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(query.to) ? query.to : '';

  if (!fromKey && !toKey) {
    const preset = String(query.preset || 'all').toLowerCase();
    if (preset === 'today') {
      fromKey = todayStr;
      toKey = todayStr;
    } else if (preset === 'yesterday') {
      const yest = shiftDays(-1);
      fromKey = yest;
      toKey = yest;
    } else if (preset === '7d') {
      fromKey = shiftDays(-6);
      toKey = todayStr;
    } else if (preset === '30d') {
      fromKey = shiftDays(-29);
      toKey = todayStr;
    } else if (preset === 'month') {
      fromKey = `${String(y)}-${String(m).padStart(2, '0')}-01`;
      toKey = todayStr;
    }
  }
  return { fromKey, toKey, todayStr };
}

async function computeCollectionReport(req) {
  const isShopkeeper = ['Shopkeeper', 'Store Manager'].includes(req.user.role);
  let allowedStoreIds = null;

  if (isShopkeeper) {
    const staffs = await StoreStaff.find({ userId: req.user.id, status: 'ACTIVE' }).lean();
    const managedStores = await Store.find({ managerId: req.user.id }).lean();
    const set = new Set([
      ...staffs.map((s) => s.storeId),
      ...managedStores.map((s) => s.id),
      ...(req.user.storeId ? [req.user.storeId] : [])
    ].filter(Boolean));
    allowedStoreIds = Array.from(set);
  } else if (req.query.storeId && req.query.storeId !== 'all' && req.query.storeId !== 'ALL') {
    allowedStoreIds = [String(req.query.storeId)];
  }

  let orderQuery = {};
  if (allowedStoreIds) {
    orderQuery = {
      $or: [
        { storeId: { $in: allowedStoreIds } },
        ...(isShopkeeper ? [{ shopkeeperId: req.user.id }] : [])
      ]
    };
  }

  const [rawOrders, allStores, allProducts] = await Promise.all([
    Order.find(orderQuery).sort({ createdAt: -1 }).lean(),
    Store.find({}).lean(),
    Product.find({}).select('id name categoryId categoryName unit mrp defaultPrice hsnCode gstRate upc barcode').lean()
  ]);

  const storesMap = new Map(allStores.map((s) => [s.id, s]));
  const productsMap = new Map(allProducts.map((p) => [p.id, p]));

  const { fromKey, toKey } = resolveDateRangeKeys(req.query);
  const paymentFilter = String(req.query.paymentMethod || 'ALL').toUpperCase();
  const statusFilter = String(req.query.status || 'ALL').toUpperCase();

  const dateFiltered = rawOrders.filter((o) => {
    const dk = toIstDateKey(o.createdAt);
    if (fromKey && dk < fromKey) return false;
    if (toKey && dk > toKey) return false;

    const st = (o.orderStatus || o.status || 'PLACED').toUpperCase();
    if (statusFilter === 'DELIVERED' && st !== 'DELIVERED') return false;
    if (statusFilter === 'CANCELLED' && !['CANCELLED', 'REJECTED'].includes(st)) return false;
    if (statusFilter === 'ACTIVE' && ['DELIVERED', 'CANCELLED', 'REJECTED'].includes(st)) return false;

    const pm = (o.paymentMethod || 'COD').toUpperCase();
    const wUsed = Number(o.walletUsed) || 0;
    if (paymentFilter === 'COD' && pm !== 'COD') return false;
    if (paymentFilter === 'ONLINE' && !['UPI', 'CARD'].includes(pm)) return false;
    if (paymentFilter === 'WALLET' && pm !== 'WALLET' && wUsed <= 0) return false;

    return true;
  });

  const summary = {
    totalOrders: dateFiltered.length,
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
  };

  const dailyMap = new Map();
  const hsnMap = new Map();
  const riderMap = new Map();
  const enrichedOrders = [];

  for (const ord of dateFiltered) {
    const st = (ord.orderStatus || ord.status || 'PLACED').toUpperCase();
    const isCancelled = ['CANCELLED', 'REJECTED'].includes(st);
    const isDelivered = st === 'DELIVERED';
    const dateKey = toIstDateKey(ord.createdAt) || 'Unknown';
    const storeObj = storesMap.get(ord.storeId);
    const storeName = storeObj?.name || ord.storeId || 'Main Store';

    const inv = await buildInvoicePayload(ord, {
      preloadedStoresMap: storesMap,
      preloadedProductsMap: productsMap,
      autoEnsureInvoice: false
    });

    const pm = (ord.paymentMethod || 'COD').toUpperCase();
    const walletUsed = round2(Number(ord.walletUsed) || 0);
    const netAfterWallet = round2(Number(ord.grandTotal) || 0);
    const cashPart = !isCancelled && pm === 'COD' ? netAfterWallet : 0;
    const onlinePart = !isCancelled && ['UPI', 'CARD'].includes(pm) ? netAfterWallet : 0;
    const walletPart = !isCancelled ? walletUsed : 0;
    const totalOrderCollection = round2(cashPart + onlinePart + walletPart);

    const dayRow = dailyMap.get(dateKey) || {
      date: dateKey,
      totalOrders: 0,
      deliveredOrders: 0,
      cancelledOrders: 0,
      cashAmount: 0,
      onlineAmount: 0,
      walletUsed: 0,
      taxableValue: 0,
      totalGst: 0,
      deliveryFees: 0,
      discounts: 0,
      netCollection: 0
    };
    dayRow.totalOrders += 1;

    if (isCancelled) {
      summary.cancelledOrders += 1;
      dayRow.cancelledOrders += 1;
    } else {
      summary.validOrders += 1;
      if (isDelivered) {
        summary.deliveredOrders += 1;
        dayRow.deliveredOrders += 1;
        summary.deliveredCollection = round2(summary.deliveredCollection + totalOrderCollection);
        summary.deliveredCodCash = round2(summary.deliveredCodCash + cashPart);
      } else {
        summary.activeOrders += 1;
        summary.pendingCodCash = round2(summary.pendingCodCash + cashPart);
      }

      summary.grossCollection = round2(summary.grossCollection + totalOrderCollection);
      summary.codCollection = round2(summary.codCollection + cashPart);
      summary.onlineCollection = round2(summary.onlineCollection + onlinePart);
      summary.walletCollection = round2(summary.walletCollection + walletPart);

      summary.totalTaxableValue = round2(summary.totalTaxableValue + inv.totals.totalTaxable);
      summary.totalCgst = round2(summary.totalCgst + inv.totals.totalCgst);
      summary.totalSgst = round2(summary.totalSgst + inv.totals.totalSgst);
      summary.totalGst = round2(summary.totalGst + inv.totals.totalGst);
      summary.totalDeliveryFees = round2(summary.totalDeliveryFees + inv.totals.deliveryFee);
      summary.totalDiscounts = round2(summary.totalDiscounts + inv.totals.couponDiscount);
      summary.totalTips = round2(summary.totalTips + inv.totals.tip);

      dayRow.cashAmount = round2(dayRow.cashAmount + cashPart);
      dayRow.onlineAmount = round2(dayRow.onlineAmount + onlinePart);
      dayRow.walletUsed = round2(dayRow.walletUsed + walletPart);
      dayRow.taxableValue = round2(dayRow.taxableValue + inv.totals.totalTaxable);
      dayRow.totalGst = round2(dayRow.totalGst + inv.totals.totalGst);
      dayRow.deliveryFees = round2(dayRow.deliveryFees + inv.totals.deliveryFee);
      dayRow.discounts = round2(dayRow.discounts + inv.totals.couponDiscount);
      dayRow.netCollection = round2(dayRow.netCollection + totalOrderCollection);

      // Aggregate HSN + GST Tax Slabs
      for (const li of inv.lineItems) {
        const hsnKey = `${li.hsnCode}__${li.gstRate}`;
        const hRow = hsnMap.get(hsnKey) || {
          hsnCode: li.hsnCode,
          sampleItem: li.name,
          gstRate: li.gstRate,
          qtySold: 0,
          taxableValue: 0,
          cgst: 0,
          sgst: 0,
          totalTax: 0,
          grossTotal: 0
        };
        hRow.qtySold += li.qty;
        hRow.taxableValue = round2(hRow.taxableValue + li.taxableValue);
        hRow.cgst = round2(hRow.cgst + li.cgstAmt);
        hRow.sgst = round2(hRow.sgst + li.sgstAmt);
        hRow.totalTax = round2(hRow.totalTax + li.cgstAmt + li.sgstAmt);
        hRow.grossTotal = round2(hRow.grossTotal + li.total);
        hsnMap.set(hsnKey, hRow);
      }

      // Rider Settlement Aggregation
      if (ord.driverId || (ord.driverName && ord.driverName !== 'Assigning soon')) {
        const rKey = ord.driverId || ord.driverName;
        const rRow = riderMap.get(rKey) || {
          driverId: ord.driverId || rKey,
          driverName: ord.driverName || 'Delivery Partner',
          driverPhone: ord.driverPhone || '',
          assignedOrders: 0,
          deliveredOrders: 0,
          codOrdersCount: 0,
          codCashCollected: 0,
          pendingCodWithRider: 0,
          onlineDeliveredAmount: 0,
          tipsEarned: 0
        };
        rRow.assignedOrders += 1;
        if (isDelivered) {
          rRow.deliveredOrders += 1;
          if (cashPart > 0) {
            rRow.codOrdersCount += 1;
            rRow.codCashCollected = round2(rRow.codCashCollected + cashPart);
          }
          rRow.onlineDeliveredAmount = round2(rRow.onlineDeliveredAmount + onlinePart);
          rRow.tipsEarned = round2(rRow.tipsEarned + inv.totals.tip);
        } else if (cashPart > 0) {
          rRow.pendingCodWithRider = round2(rRow.pendingCodWithRider + cashPart);
        }
        riderMap.set(rKey, rRow);
      }
    }

    dailyMap.set(dateKey, dayRow);

    enrichedOrders.push({
      id: ord.id,
      invoiceNumber: inv.invoiceNumber,
      hasSavedInvoice: Boolean(ord.invoiceNumber),
      handoverWithInvoice: Boolean(ord.handoverWithInvoice),
      createdAt: ord.createdAt,
      deliveredAt: ord.deliveredAt,
      date: dateKey,
      storeId: ord.storeId,
      storeName,
      customerName: ord.customerName || 'Customer',
      customerPhone: ord.customerPhone || '',
      address: ord.address || '',
      itemsCount: inv.totals.totalQty,
      paymentMethod: pm,
      paymentStatus: ord.paymentStatus || 'PENDING',
      orderStatus: st,
      driverName: ord.driverName && ord.driverName !== 'Assigning soon' ? ord.driverName : '-',
      taxableValue: inv.totals.totalTaxable,
      cgst: inv.totals.totalCgst,
      sgst: inv.totals.totalSgst,
      totalGst: inv.totals.totalGst,
      deliveryFee: inv.totals.deliveryFee,
      discountAmount: inv.totals.couponDiscount,
      tip: inv.totals.tip,
      walletUsed: walletPart,
      cashAmount: cashPart,
      onlineAmount: onlinePart,
      invoiceTotal: inv.totals.invoiceTotal,
      totalCollection: totalOrderCollection,
      netPayable: netAfterWallet
    });
  }

  return {
    filters: {
      from: fromKey,
      to: toKey,
      paymentMethod: paymentFilter,
      status: statusFilter,
      storeId: allowedStoreIds?.length === 1 ? allowedStoreIds[0] : 'all'
    },
    summary,
    orders: enrichedOrders,
    dailyBreakdown: Array.from(dailyMap.values()).sort((a, b) => b.date.localeCompare(a.date)),
    hsnSummary: Array.from(hsnMap.values()).sort((a, b) => b.grossTotal - a.grossTotal),
    riderSettlement: Array.from(riderMap.values()).sort((a, b) => b.codCashCollected - a.codCashCollected)
  };
}

// GET /api/analytics/reports (Collection, Invoice Register, Daily Summary, GST/HSN & Rider Cash Settlement)
router.get('/reports', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const report = await computeCollectionReport(req);
    return res.json(report);
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// GET /api/analytics/reports/export.csv (Downloadable Excel-ready CSV for orders | daily | hsn | riders)
router.get('/reports/export.csv', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const report = await computeCollectionReport(req);
    const type = String(req.query.type || 'orders').toLowerCase();

    const csvCell = (val) => {
      const s = String(val ?? '').replace(/"/g, '""');
      return `"${s}"`;
    };
    const toCsv = (headers, rows) => {
      const lines = [headers.map(csvCell).join(',')];
      for (const r of rows) lines.push(r.map(csvCell).join(','));
      return '\uFEFF' + lines.join('\r\n');
    };

    let csvContent = '';
    if (type === 'daily') {
      csvContent = toCsv(
        ['Date', 'Total Orders', 'Delivered Orders', 'Cancelled Orders', 'Cash (COD) INR', 'Online (UPI/Card) INR', 'Wallet Redeemed INR', 'Taxable Value INR', 'Total GST INR', 'Delivery Fees INR', 'Discounts INR', 'Total Net Collection INR'],
        report.dailyBreakdown.map((d) => [
          d.date, d.totalOrders, d.deliveredOrders, d.cancelledOrders,
          d.cashAmount.toFixed(2), d.onlineAmount.toFixed(2), d.walletUsed.toFixed(2),
          d.taxableValue.toFixed(2), d.totalGst.toFixed(2), d.deliveryFees.toFixed(2),
          d.discounts.toFixed(2), d.netCollection.toFixed(2)
        ])
      );
    } else if (type === 'hsn') {
      csvContent = toCsv(
        ['HSN Code', 'Sample Item Description', 'GST Rate (%)', 'Qty Sold', 'Taxable Value (INR)', 'CGST (INR)', 'SGST (INR)', 'Total GST (INR)', 'Gross Sales (INR)'],
        report.hsnSummary.map((h) => [
          h.hsnCode, h.sampleItem, h.gstRate.toFixed(2), h.qtySold,
          h.taxableValue.toFixed(2), h.cgst.toFixed(2), h.sgst.toFixed(2),
          h.totalTax.toFixed(2), h.grossTotal.toFixed(2)
        ])
      );
    } else if (type === 'riders') {
      csvContent = toCsv(
        ['Rider Name', 'Phone', 'Assigned Orders', 'Delivered Orders', 'COD Orders', 'COD Cash Collected (INR)', 'Pending COD in Transit (INR)', 'Online Delivered (INR)', 'Tips Earned (INR)'],
        report.riderSettlement.map((r) => [
          r.driverName, r.driverPhone, r.assignedOrders, r.deliveredOrders, r.codOrdersCount,
          r.codCashCollected.toFixed(2), r.pendingCodWithRider.toFixed(2),
          r.onlineDeliveredAmount.toFixed(2), r.tipsEarned.toFixed(2)
        ])
      );
    } else {
      csvContent = toCsv(
        ['Order ID', 'Invoice Number', 'Date (IST)', 'Store Branch', 'Customer Name', 'Phone', 'Address', 'Items Qty', 'Order Status', 'Payment Mode', 'Payment Status', 'Rider', 'Taxable Value (INR)', 'CGST (INR)', 'SGST (INR)', 'Total GST (INR)', 'Delivery Fee (INR)', 'Coupon Discount (INR)', 'Wallet Paid (INR)', 'Cash COD (INR)', 'Online Paid (INR)', 'Total Collection (INR)'],
        report.orders.map((o) => [
          o.id, o.invoiceNumber, o.date, o.storeName, o.customerName, o.customerPhone, o.address,
          o.itemsCount, o.orderStatus, o.paymentMethod, o.paymentStatus, o.driverName,
          o.taxableValue.toFixed(2), o.cgst.toFixed(2), o.sgst.toFixed(2), o.totalGst.toFixed(2),
          o.deliveryFee.toFixed(2), o.discountAmount.toFixed(2), o.walletUsed.toFixed(2),
          o.cashAmount.toFixed(2), o.onlineAmount.toFixed(2), o.totalCollection.toFixed(2)
        ])
      );
    }

    const todayKey = toIstDateKey(new Date());
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="kirana_bazar_${type}_report_${todayKey}.csv"`);
    return res.send(csvContent);
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

export default router;
