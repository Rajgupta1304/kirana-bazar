import express from 'express';
import Order from '../models/Order.js';
import StoreInventory from '../models/StoreInventory.js';
import Store from '../models/Store.js';
import StoreStaff from '../models/StoreStaff.js';
import DeliveryTask from '../models/DeliveryTask.js';
import Product from '../models/Product.js';
import Coupon from '../models/Coupon.js';
import PriceChangeRequest from '../models/PriceChangeRequest.js';
import Counter from '../models/Counter.js';
import { isMongoConnected } from '../db/connect.js';
import { createNotification } from './notificationRoutes.js';
import { calculateCouponDiscount } from './couponRoutes.js';
import { authMiddleware, requireShopkeeper } from '../middleware/authMiddleware.js';
import { emitRealtimeEvent } from '../utils/realtime.js';
import {
  resolveProductTaxMeta,
  ensureOrderInvoice,
  buildInvoicePayload,
  renderBlinkitInvoiceHtml
} from '../utils/invoiceGenerator.js';

const router = express.Router();

// Logical sequential order ID generator (ORD-1001, ORD-1002, ORD-1003...)
let memoryOrderSeq = 1000;
async function genOrderId() {
  if (isMongoConnected) {
    try {
      const counter = await Counter.findOneAndUpdate(
        { _id: 'order_seq' },
        { $inc: { seq: 1 } },
        { new: true, upsert: true, setDefaultsOnInsert: true }
      );
      if (counter && counter.seq) {
        if (counter.seq < 1001) {
          const bumped = await Counter.findOneAndUpdate(
            { _id: 'order_seq' },
            { $set: { seq: 1001 } },
            { new: true }
          );
          return `ORD-${String(bumped.seq).padStart(4, '0')}`;
        }
        return `ORD-${String(counter.seq).padStart(4, '0')}`;
      }
    } catch (_) {}
  }
  memoryOrderSeq += 1;
  return `ORD-${String(memoryOrderSeq).padStart(4, '0')}`;
}
const genTaskId = () => `DTK-${Date.now().toString().slice(-6)}${Math.floor(10 + Math.random() * 90)}`;

function sanitizeOrderForUser(orderDoc, user) {
  const obj = orderDoc.toObject ? orderDoc.toObject() : { ...orderDoc };
  if (user?.role === 'Delivery Partner') {
    delete obj.deliveryOtp;
    delete obj.deliveryOtpExpiresAt;
  }
  return obj;
}

async function getShopkeeperStoreIds(user) {
  const staffs = await StoreStaff.find({ userId: user.id, status: 'ACTIVE' }).lean();
  const ids = staffs.map(s => s.storeId);
  if (user.storeId && !ids.includes(user.storeId)) ids.push(user.storeId);
  return ids;
}

// GET /api/orders (Authenticated & strictly role-scoped)
router.get('/', authMiddleware, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    let query = {};
    const { storeId, shopkeeperId } = req.query;

    if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
      const storeIds = await getShopkeeperStoreIds(req.user);
      query.storeId = { $in: storeIds };
    } else if (req.user.role === 'Customer') {
      query.userId = req.user.id;
    } else if (req.user.role === 'Delivery Partner') {
      query.$or = [
        { driverId: req.user.id },
        { deliveryPartnerId: req.user.id },
        { orderStatus: 'READY_FOR_PICKUP', driverId: null }
      ];
    } else if (storeId || shopkeeperId) {
      query.storeId = storeId || shopkeeperId;
    }

    const orders = await Order.find(query).sort({ createdAt: -1 }).lean();
    res.json(orders.map(o => sanitizeOrderForUser(o, req.user)));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/orders (Authenticated checkout with atomic stock deduction, server-side pricing & coupons)
router.post('/', authMiddleware, async (req, res) => {
  const deducted = [];
  try {
    const {
      items,
      customerDetails,
      tip = 0,
      paymentMethod = 'COD',
      storeId = 'store_1',
      couponCode = '',
      deliveryInstructions = '',
      useWallet = false
    } = req.body;

    const userId = req.user.id;
    if (!Array.isArray(items) || items.length === 0) {
      return res.status(400).json({ error: 'Order must contain at least one item' });
    }
    if (!storeId) {
      return res.status(400).json({ error: 'storeId is required' });
    }
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const safeTip = Math.max(0, Math.min(500, Number(tip) || 0));
    const allowedPayments = ['UPI', 'Card', 'COD', 'WALLET'];
    const safePayment = allowedPayments.includes(paymentMethod) ? paymentMethod : 'COD';

    const store = await Store.findOne({ id: storeId }).lean();
    if (!store) return res.status(404).json({ error: 'Store not found' });

    // Resolve customer info from DB if missing in body
    const User = (await import('../models/User.js')).default;
    const dbUser = await User.findOne({ id: userId }).lean();
    const resolvedName = (customerDetails?.name || dbUser?.name || req.user.name || 'Customer').trim();
    const resolvedPhone = (customerDetails?.phone || dbUser?.phone || req.user.phone || '').trim();
    const resolvedAddress = (typeof customerDetails?.address === 'string' && customerDetails.address.trim())
      ? customerDetails.address.trim()
      : (dbUser?.address || '').trim();

    if (!resolvedAddress) {
      return res.status(400).json({ error: 'Delivery address is required. Please add your address before ordering.' });
    }
    if (!resolvedPhone) {
      return res.status(400).json({ error: 'Customer phone number is required.' });
    }

    // Fetch master products, branch inventories, and approved price requests
    const productIds = items.map(i => i.id || i.productId).filter(Boolean);
    const [masterProducts, inventories, approvedPriceReqs] = await Promise.all([
      Product.find({ id: { $in: productIds } }).lean(),
      StoreInventory.find({ storeId, productId: { $in: productIds } }).lean(),
      PriceChangeRequest.find({ storeId, productId: { $in: productIds }, status: 'APPROVED' }).sort({ updatedAt: -1 }).lean()
    ]);

    let totalAmount = 0;
    const finalItems = [];

    for (const item of items) {
      const pId = item.id || item.productId;
      const qty = Math.floor(Number(item.quantity));
      if (!pId || !Number.isFinite(qty) || qty <= 0 || qty > 99) {
        return res.status(400).json({ error: `Invalid quantity for item ${item.name || pId}` });
      }

      const masterProd = masterProducts.find(p => p.id === pId);
      const inventory = inventories.find(inv => inv.productId === pId);
      if (!masterProd && !inventory) {
        return res.status(404).json({ error: `Item ${item.name || pId} is not available in this store.` });
      }

      if (!inventory || inventory.stock < qty) {
        const available = inventory ? inventory.stock : 0;
        return res.status(400).json({
          error: available <= 0
            ? `${masterProd?.name || item.name || 'Item'} is out of stock.`
            : `Only ${available} unit(s) of ${masterProd?.name || item.name || 'Item'} available.`
        });
      }

      const approvedReq = approvedPriceReqs.find(r => r.productId === pId);
      const approvedPrice = approvedReq ? Number(approvedReq.counterPrice || approvedReq.requestedPrice) : null;
      const itemPrice = (approvedPrice && approvedPrice > 0)
        ? approvedPrice
        : (masterProd?.defaultPrice || masterProd?.price || inventory.price || inventory.sellingPrice || 30);

      const itemMrp = Math.max(
        Number(masterProd?.mrp || inventory?.mrp || itemPrice),
        itemPrice
      );
      const taxMeta = resolveProductTaxMeta(masterProd || item, masterProd);

      const itemTotal = itemPrice * qty;
      totalAmount += itemTotal;

      finalItems.push({
        productId: pId,
        name: masterProd?.name || item.name || 'Grocery Item',
        quantity: qty,
        unitPrice: itemPrice,
        mrp: itemMrp,
        hsnCode: taxMeta.hsnCode,
        gstRate: taxMeta.gstRate,
        upc: taxMeta.upc,
        total: itemTotal,
        unit: masterProd?.unit || item.unit || '1 unit',
        id: pId,
        price: itemPrice
      });
    }

    // Validate optional coupon server-side
    let appliedCouponCode = '';
    let discountAmount = 0;
    if (couponCode && typeof couponCode === 'string' && couponCode.trim()) {
      const coupon = await Coupon.findOne({ code: couponCode.trim().toUpperCase() });
      if (!coupon) {
        return res.status(400).json({ error: `Invalid coupon code: ${couponCode}` });
      }
      const check = calculateCouponDiscount(coupon, totalAmount);
      if (!check.valid) {
        return res.status(400).json({ error: check.error });
      }
      appliedCouponCode = coupon.code;
      discountAmount = check.discount;
    }

    // Atomically deduct stock for each item with rollback on failure
    for (const item of finalItems) {
      const updatedInv = await StoreInventory.findOneAndUpdate(
        { storeId, productId: item.productId, stock: { $gte: item.quantity } },
        { $inc: { stock: -item.quantity } },
        { new: true }
      );
      if (!updatedInv) {
        // Rollback already-deducted items
        for (const d of deducted) {
          await StoreInventory.updateOne({ storeId, productId: d.productId }, { $inc: { stock: d.quantity } });
        }
        return res.status(409).json({ error: `${item.name} just went out of stock. Please adjust your cart.` });
      }
      deducted.push({ productId: item.productId, quantity: item.quantity, newStock: updatedInv.stock });
    }

    const deliveryFee = totalAmount >= 500 ? 0 : 15;
    const preWalletTotal = Math.max(0, totalAmount - discountAmount + deliveryFee + safeTip);
    let walletUsed = 0;
    const orderId = await genOrderId();

    // Atomic Kirana Cash Wallet deduction if requested
    if (useWallet || safePayment === 'WALLET') {
      const availableBal = Number(dbUser?.walletBalance || 0);
      const wantToUse = Math.min(availableBal, preWalletTotal);
      if (safePayment === 'WALLET' && availableBal < preWalletTotal) {
        for (const d of deducted) {
          await StoreInventory.updateOne({ storeId, productId: d.productId }, { $inc: { stock: d.quantity } });
        }
        return res.status(400).json({ error: `Insufficient Kirana Cash balance (₹${availableBal} available, ₹${preWalletTotal} needed).` });
      }
      if (wantToUse > 0) {
        const walletTxn = {
          id: `wtx_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
          type: 'DEBIT',
          amount: wantToUse,
          description: `Paid for Order #${orderId}`,
          orderId,
          createdAt: new Date()
        };
        const walletUpdated = await User.findOneAndUpdate(
          { id: userId, walletBalance: { $gte: wantToUse } },
          {
            $inc: { walletBalance: -wantToUse },
            $push: { walletTransactions: { $each: [walletTxn], $slice: -100 } }
          },
          { new: true }
        );
        if (walletUpdated) {
          walletUsed = wantToUse;
        }
      }
    }

    const grandTotal = Math.max(0, preWalletTotal - walletUsed);
    const deliveryOtp = Math.floor(1000 + Math.random() * 9000).toString();

    const newOrderObj = {
      id: orderId,
      userId,
      storeId,
      customerName: resolvedName,
      customerPhone: resolvedPhone,
      address: resolvedAddress,
      items: finalItems,
      totalAmount,
      deliveryFee,
      tip: safeTip,
      couponCode: appliedCouponCode,
      discountAmount,
      walletUsed,
      deliveryInstructions: String(deliveryInstructions || '').trim().slice(0, 200),
      grandTotal,
      paymentMethod: grandTotal === 0 && walletUsed > 0 ? 'WALLET' : safePayment,
      paymentStatus: grandTotal === 0 && walletUsed > 0 ? 'SUCCESS' : (safePayment === 'COD' ? 'COD_PENDING' : 'PENDING'),
      orderStatus: 'PLACED',
      status: 'PLACED',
      deliveryOtp,
      deliveryOtpExpiresAt: new Date(Date.now() + 2 * 60 * 60 * 1000),
      shopkeeperId: store.managerId || '',
      createdAt: new Date()
    };

    const createdOrder = await Order.create(newOrderObj);

    // Record InventoryTransaction audit rows & increment coupon usage
    try {
      const InventoryTransaction = (await import('../models/InventoryTransaction.js')).default;
      await InventoryTransaction.insertMany(deducted.map(d => ({
        storeId,
        productId: d.productId,
        type: 'ORDER_DEDUCT',
        quantity: d.quantity,
        previousStock: d.newStock + d.quantity,
        newStock: d.newStock,
        reason: `Order ${createdOrder.id}`,
        createdBy: userId
      })));
    } catch (_) {}

    if (appliedCouponCode) {
      await Coupon.updateOne({ code: appliedCouponCode }, { $inc: { usageCount: 1 } }).catch(() => {});
    }

    if (store.managerId) {
      await createNotification(store.managerId, createdOrder.id, 'New Order Received', `Order ${createdOrder.id} for ₹${createdOrder.grandTotal}`);
    }

    emitRealtimeEvent('order:created', {
      orderId: createdOrder.id,
      storeId: createdOrder.storeId,
      grandTotal: createdOrder.grandTotal,
      customerName: createdOrder.customerName,
      orderStatus: createdOrder.orderStatus,
      createdAt: createdOrder.createdAt
    });

    return res.status(201).json(createdOrder);
  } catch (err) {
    // Rollback stock if Order.create failed after deduction
    for (const d of deducted) {
      await StoreInventory.updateOne({ storeId: req.body?.storeId || 'store_1', productId: d.productId }, { $inc: { stock: d.quantity } }).catch(() => {});
    }
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/orders/:id/status
router.patch('/:id/status', authMiddleware, async (req, res) => {
  try {
    const { status, orderStatus, cancelReason, handoverWithInvoice } = req.body;
    const targetStatus = (orderStatus || status || '').toUpperCase();

    const VALID_STATUSES = ['PLACED', 'CONFIRMED', 'PICKING', 'PACKED', 'READY_FOR_PICKUP', 'ASSIGNED_TO_RIDER', 'PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED', 'CANCELLED'];
    if (!VALID_STATUSES.includes(targetStatus)) {
      return res.status(400).json({ error: `Invalid order status: ${targetStatus}` });
    }
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const existingOrder = await Order.findOne({ id: req.params.id });
    if (!existingOrder) return res.status(404).json({ error: 'Order not found' });

    const currentStatus = (existingOrder.orderStatus || existingOrder.status || '').toUpperCase();
    if (['DELIVERED', 'CANCELLED'].includes(currentStatus) && !['Admin', 'Super Admin'].includes(req.user.role)) {
      return res.status(400).json({ error: `Order is already ${currentStatus} and cannot be modified.` });
    }

    // Customer self-cancellation (only while PENDING/PLACED/CONFIRMED)
    if (req.user.role === 'Customer') {
      if (existingOrder.userId !== req.user.id) {
        return res.status(403).json({ error: 'Forbidden. You can only cancel your own order.' });
      }
      if (targetStatus !== 'CANCELLED') {
        return res.status(403).json({ error: 'Customers can only cancel orders.' });
      }
      if (!['PENDING', 'PLACED', 'CONFIRMED'].includes(currentStatus)) {
        return res.status(400).json({ error: 'Order cannot be cancelled after packing has started.' });
      }
    } else if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
      const storeIds = await getShopkeeperStoreIds(req.user);
      if (!storeIds.includes(existingOrder.storeId)) {
        return res.status(403).json({ error: 'Forbidden. You do not manage the store for this order.' });
      }
    } else if (req.user.role === 'Delivery Partner') {
      if (targetStatus === 'DELIVERED') {
        return res.status(400).json({ error: 'Please verify the customer 4-digit delivery OTP to complete delivery.' });
      }
      if (!['ASSIGNED_TO_RIDER', 'PICKED_UP', 'OUT_FOR_DELIVERY'].includes(targetStatus)) {
        return res.status(403).json({ error: 'Delivery partners can only accept/pick up or mark out for delivery.' });
      }
      let dTask = await DeliveryTask.findOne({ orderId: existingOrder.id });
      if (!dTask) {
        dTask = await DeliveryTask.create({
          id: genTaskId(),
          orderId: existingOrder.id,
          storeId: existingOrder.storeId || 'store_1',
          deliveryPartnerId: req.user.id,
          status: 'PICKED_UP'
        });
      } else {
        if (dTask.deliveryPartnerId && dTask.deliveryPartnerId !== req.user.id) {
          return res.status(403).json({ error: 'Forbidden. Task assigned to another rider.' });
        }
        dTask.deliveryPartnerId = req.user.id;
        dTask.status = targetStatus === 'OUT_FOR_DELIVERY' ? 'OUT_FOR_DELIVERY' : 'PICKED_UP';
        await dTask.save();
      }
    } else if (!['Admin', 'Super Admin'].includes(req.user.role)) {
      return res.status(403).json({ error: 'Forbidden. Invalid role for this action.' });
    }

    const updateFields = {
      orderStatus: targetStatus,
      status: targetStatus
    };
    if (handoverWithInvoice !== undefined) {
      updateFields.handoverWithInvoice = Boolean(handoverWithInvoice);
    } else if (['PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED'].includes(targetStatus) && existingOrder.invoiceNumber) {
      updateFields.handoverWithInvoice = true;
    }
    if (['PACKED', 'READY_FOR_PICKUP', 'ASSIGNED_TO_RIDER', 'PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED'].includes(targetStatus) && !existingOrder.invoiceNumber) {
      const withInv = await ensureOrderInvoice(existingOrder, req.user.name || req.user.role || 'Shopkeeper');
      if (withInv?.invoiceNumber) {
        updateFields.invoiceNumber = withInv.invoiceNumber;
        updateFields.invoiceGeneratedAt = withInv.invoiceGeneratedAt || new Date();
        updateFields.invoiceGeneratedBy = withInv.invoiceGeneratedBy || req.user.name || req.user.role || 'Shopkeeper';
      }
      if (['PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED'].includes(targetStatus)) {
        updateFields.handoverWithInvoice = true;
      }
    }
    if (targetStatus === 'CANCELLED' && cancelReason) {
      updateFields.cancelReason = String(cancelReason).trim().slice(0, 200);
    }
    if (req.user.role === 'Delivery Partner') {
      updateFields.driverId = req.user.id;
      updateFields.deliveryPartnerId = req.user.id;
      updateFields.driverName = req.user.name || existingOrder.driverName || 'Delivery Partner';
      updateFields.driverPhone = req.user.phone || existingOrder.driverPhone || '';
    }
    if (targetStatus === 'DELIVERED') {
      updateFields.deliveredAt = new Date();
      updateFields.etaMinutes = 0;
      if (existingOrder.paymentMethod === 'COD') {
        updateFields.paymentStatus = 'SUCCESS';
      }
    }

    // Auto-restock inventory when transitioning to CANCELLED
    if (targetStatus === 'CANCELLED' && currentStatus !== 'CANCELLED') {
      const InventoryTransaction = (await import('../models/InventoryTransaction.js')).default;
      for (const item of existingOrder.items || []) {
        const pId = item.productId || item.id;
        const qty = Number(item.quantity) || 0;
        if (pId && qty > 0) {
          const inv = await StoreInventory.findOneAndUpdate(
            { storeId: existingOrder.storeId, productId: pId },
            { $inc: { stock: qty } },
            { new: true }
          );
          if (inv) {
            await InventoryTransaction.create({
              storeId: existingOrder.storeId,
              productId: pId,
              type: 'ORDER_CANCEL',
              quantity: qty,
              previousStock: inv.stock - qty,
              newStock: inv.stock,
              reason: `Order ${existingOrder.id} cancelled`,
              createdBy: req.user.id
            }).catch(() => {});
          }
        }
      }
      if (existingOrder.walletUsed > 0 && existingOrder.userId) {
        try {
          const User = (await import('../models/User.js')).default;
          await User.findOneAndUpdate(
            { id: existingOrder.userId },
            {
              $inc: { walletBalance: existingOrder.walletUsed },
              $push: {
                walletTransactions: {
                  $each: [{
                    id: `wtx_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
                    type: 'CREDIT',
                    amount: existingOrder.walletUsed,
                    description: `Refund for cancelled Order #${existingOrder.id}`,
                    orderId: existingOrder.id,
                    createdAt: new Date()
                  }],
                  $slice: -100
                }
              }
            }
          );
        } catch (_) {}
      }
      if (existingOrder.paymentStatus === 'SUCCESS') {
        updateFields.paymentStatus = 'REFUNDED';
      }
    }

    const updated = await Order.findOneAndUpdate(
      { id: req.params.id },
      { $set: updateFields },
      { new: true, runValidators: true }
    );

    if (targetStatus === 'READY_FOR_PICKUP' && !updated.deliveryTaskId) {
      const dTask = await DeliveryTask.create({
        id: genTaskId(),
        orderId: updated.id,
        storeId: updated.storeId,
        status: 'PENDING'
      });
      await Order.updateOne({ id: updated.id }, { deliveryTaskId: dTask.id });
    }

    const msgs = {
      'CONFIRMED': 'Your order has been confirmed by the store.',
      'PICKING': 'Your order is being picked.',
      'PACKED': 'Your order is packed.',
      'READY_FOR_PICKUP': 'Your order is ready for rider pickup.',
      'OUT_FOR_DELIVERY': 'Your order is out for delivery.',
      'DELIVERED': 'Your order has been delivered successfully.',
      'CANCELLED': 'Your order has been cancelled.'
    };
    await createNotification(updated.userId, updated.id, 'Order Status Updated', msgs[targetStatus] || `Order status: ${targetStatus}`);

    emitRealtimeEvent('order:updated', {
      orderId: updated.id,
      storeId: updated.storeId,
      orderStatus: updated.orderStatus,
      driverId: updated.driverId
    });

    return res.json(sanitizeOrderForUser(updated, req.user));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/orders/:id/assign (Manual Rider Assignment)
router.post('/:id/assign', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { deliveryPartnerId } = req.body;
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const User = (await import('../models/User.js')).default;
    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
      const storeIds = await getShopkeeperStoreIds(req.user);
      if (!storeIds.includes(order.storeId)) {
        return res.status(403).json({ error: 'Forbidden. You do not manage this store.' });
      }
    }

    let rider = await User.findOne({ id: deliveryPartnerId, role: 'Delivery Partner' });
    if (!rider) {
      const Driver = (await import('../models/Driver.js')).default;
      rider = await Driver.findOne({ id: deliveryPartnerId });
    }
    if (!rider) return res.status(404).json({ error: 'Rider not found' });

    let dTask = await DeliveryTask.findOne({ orderId: order.id });
    if (!dTask) {
      dTask = await DeliveryTask.create({
        id: genTaskId(),
        orderId: order.id,
        storeId: order.storeId,
        status: 'ASSIGNED',
        deliveryPartnerId: rider.id
      });
      order.deliveryTaskId = dTask.id;
    } else {
      dTask.deliveryPartnerId = rider.id;
      dTask.status = 'ASSIGNED';
      await dTask.save();
    }

    order.orderStatus = 'ASSIGNED_TO_RIDER';
    order.status = 'ASSIGNED_TO_RIDER';
    order.driverId = rider.id;
    order.deliveryPartnerId = rider.id;
    order.driverName = rider.name;
    order.driverPhone = rider.phone;
    if (!order.invoiceNumber) {
      const withInv = await ensureOrderInvoice(order, req.user.name || 'Shopkeeper');
      if (withInv?.invoiceNumber) {
        order.invoiceNumber = withInv.invoiceNumber;
        order.invoiceGeneratedAt = withInv.invoiceGeneratedAt || new Date();
        order.invoiceGeneratedBy = withInv.invoiceGeneratedBy || req.user.name || 'Shopkeeper';
      }
    }
    await order.save();

    await createNotification(order.userId, order.id, 'Rider Assigned', `${rider.name} is heading to the store.`);
    await createNotification(rider.id, dTask.id, 'New Delivery Assigned', `You have been assigned to order ${order.id}.`);

    emitRealtimeEvent('order:updated', {
      orderId: order.id,
      storeId: order.storeId,
      orderStatus: order.orderStatus,
      driverId: order.driverId
    });

    return res.json(order);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Helper: Verify caller can view an order's Tax Invoice (Admin, Store Staff, Customer owner, or Assigned Rider)
async function authorizeOrderInvoiceAccess(req, order) {
  const isAdmin = ['Admin', 'Super Admin'].includes(req.user.role);
  const isOwner = req.user.role === 'Customer' && order.userId === req.user.id;
  const isAssignedRider =
    req.user.role === 'Delivery Partner' &&
    (order.driverId === req.user.id ||
      order.deliveryPartnerId === req.user.id ||
      order.orderStatus === 'READY_FOR_PICKUP');
  let isStoreStaff = false;
  if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
    const storeIds = await getShopkeeperStoreIds(req.user);
    isStoreStaff = storeIds.includes(order.storeId) || order.shopkeeperId === req.user.id;
  }
  return isAdmin || isOwner || isAssignedRider || isStoreStaff;
}

// POST /api/orders/:id/invoice/generate (Shopkeeper / Admin explicitly generates Blinkit Tax Invoice & marks Rider Handover ready)
router.post('/:id/invoice/generate', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    const allowed = await authorizeOrderInvoiceAccess(req, order);
    if (!allowed) return res.status(403).json({ error: 'Forbidden.' });

    const ensured = await ensureOrderInvoice(order, req.user.name || req.user.role || 'Shopkeeper');
    const handover = req.body?.handoverWithInvoice !== undefined ? Boolean(req.body.handoverWithInvoice) : true;

    const updated = await Order.findOneAndUpdate(
      { id: order.id },
      {
        $set: {
          invoiceNumber: ensured.invoiceNumber,
          invoiceGeneratedAt: ensured.invoiceGeneratedAt || new Date(),
          invoiceGeneratedBy: ensured.invoiceGeneratedBy || req.user.name || req.user.role || 'Shopkeeper',
          handoverWithInvoice: handover
        }
      },
      { new: true }
    );

    const payload = await buildInvoicePayload(updated);
    emitRealtimeEvent('order:updated', {
      orderId: updated.id,
      storeId: updated.storeId,
      orderStatus: updated.orderStatus,
      invoiceNumber: updated.invoiceNumber
    });

    return res.json({
      success: true,
      invoiceNumber: updated.invoiceNumber,
      handoverWithInvoice: updated.handoverWithInvoice,
      invoice: payload
    });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// GET /api/orders/:id/invoice/json (Structured Blinkit Tax Invoice JSON for Mobile App & Web Portal)
router.get('/:id/invoice/json', authMiddleware, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    const allowed = await authorizeOrderInvoiceAccess(req, order);
    if (!allowed) return res.status(403).json({ error: 'Forbidden.' });

    const statusUpper = (order.orderStatus || order.status || '').toUpperCase();
    if (statusUpper === 'CANCELLED') {
      return res.status(400).json({ error: 'Tax Invoice is not available for cancelled orders.' });
    }

    const payload = await buildInvoicePayload(order, { autoEnsureInvoice: true });
    return res.json(payload);
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// GET /api/orders/:id/invoice (Printable / Downloadable Blinkit Tax Invoice HTML Document)
router.get('/:id/invoice', authMiddleware, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).send('Order not found');

    const allowed = await authorizeOrderInvoiceAccess(req, order);
    if (!allowed) return res.status(403).send('Forbidden');

    const statusUpper = (order.orderStatus || order.status || '').toUpperCase();
    if (statusUpper === 'CANCELLED') {
      return res.status(400).send('Tax Invoice is not available for cancelled orders.');
    }

    const payload = await buildInvoicePayload(order, { autoEnsureInvoice: true });
    const autoPrint = req.query.print === '1' || req.query.print === 'true';
    const html = renderBlinkitInvoiceHtml(payload, { autoPrint });
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    return res.send(html);
  } catch (err) {
    return res.status(500).send(`Failed to render invoice: ${err.message}`);
  }
});

// GET /api/orders/:id (Authenticated & ownership-checked; OTP hidden from Riders)
router.get('/:id', authMiddleware, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    const isAdmin = ['Admin', 'Super Admin'].includes(req.user.role);
    const isOwner = req.user.role === 'Customer' && order.userId === req.user.id;
    const isAssignedRider = req.user.role === 'Delivery Partner' && (order.driverId === req.user.id || order.deliveryPartnerId === req.user.id || order.orderStatus === 'READY_FOR_PICKUP');
    let isStoreStaff = false;
    if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
      const storeIds = await getShopkeeperStoreIds(req.user);
      isStoreStaff = storeIds.includes(order.storeId);
    }
    if (!isAdmin && !isOwner && !isAssignedRider && !isStoreStaff) {
      return res.status(403).json({ error: 'Forbidden.' });
    }

    if (!order.deliveryOtp && !['DELIVERED', 'CANCELLED', 'REJECTED'].includes(order.orderStatus)) {
      order.deliveryOtp = Math.floor(1000 + Math.random() * 9000).toString();
      order.deliveryOtpExpiresAt = new Date(Date.now() + 2 * 60 * 60 * 1000);
      await order.save();
    }

    return res.json(sanitizeOrderForUser(order, req.user));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/orders/:id/generate-delivery-otp
router.post('/:id/generate-delivery-otp', authMiddleware, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    const isAuthorized = ['Admin', 'Super Admin', 'Shopkeeper', 'Store Manager'].includes(req.user.role)
      || order.userId === req.user.id
      || order.driverId === req.user.id;
    if (!isAuthorized) return res.status(403).json({ error: 'Forbidden.' });

    const otp = Math.floor(1000 + Math.random() * 9000).toString();
    order.deliveryOtp = otp;
    order.deliveryOtpExpiresAt = new Date(Date.now() + 30 * 60 * 1000);
    await order.save();

    await createNotification(
      order.userId,
      order.id,
      'Delivery OTP Generated',
      `Your delivery OTP for Order #${order.id} is ${otp}. Please share it with the rider upon arrival.`
    );

    const payload = {
      success: true,
      orderId: order.id,
      expiresAt: order.deliveryOtpExpiresAt
    };
    if (req.user.role !== 'Delivery Partner') {
      payload.deliveryOtp = otp;
    }
    return res.json(payload);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/orders/:id/verify-delivery-otp
router.post('/:id/verify-delivery-otp', authMiddleware, async (req, res) => {
  try {
    const { otp } = req.body;
    if (!otp) return res.status(400).json({ error: 'Please enter the 4-digit Delivery OTP.' });
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    const isAllowed = ['Admin', 'Super Admin', 'Shopkeeper', 'Store Manager'].includes(req.user.role)
      || (req.user.role === 'Delivery Partner' && (!order.driverId || order.driverId === req.user.id || order.deliveryPartnerId === req.user.id));
    if (!isAllowed) return res.status(403).json({ error: 'Forbidden.' });

    if (order.orderStatus === 'DELIVERED') {
      return res.json({ success: true, message: 'Order is already delivered.', order: sanitizeOrderForUser(order, req.user) });
    }

    if (!order.deliveryOtp || order.deliveryOtp.trim() !== String(otp).trim()) {
      return res.status(400).json({
        error: 'Invalid delivery OTP. Please ask the customer for the correct 4-digit OTP shown on their screen.'
      });
    }

    if (order.deliveryOtpExpiresAt && new Date() > order.deliveryOtpExpiresAt) {
      return res.status(400).json({
        error: 'Delivery OTP has expired. Please tap "Resend OTP" to generate a fresh code.'
      });
    }

    order.orderStatus = 'DELIVERED';
    order.status = 'DELIVERED';
    order.deliveredAt = new Date();
    order.etaMinutes = 0;
    order.handoverWithInvoice = true;
    if (!order.invoiceNumber) {
      const withInv = await ensureOrderInvoice(order, 'System Delivery');
      if (withInv?.invoiceNumber) {
        order.invoiceNumber = withInv.invoiceNumber;
        order.invoiceGeneratedAt = withInv.invoiceGeneratedAt || new Date();
        order.invoiceGeneratedBy = withInv.invoiceGeneratedBy || 'System Delivery';
      }
    }
    if (order.paymentMethod === 'COD') {
      order.paymentStatus = 'SUCCESS';
    }
    await order.save();

    try {
      const dTask = await DeliveryTask.findOne({ orderId: order.id });
      if (dTask) {
        dTask.status = 'DELIVERED';
        dTask.deliveredAt = new Date();
        await dTask.save();
      }
      if (order.driverId) {
        const User = (await import('../models/User.js')).default;
        await User.updateOne({ id: order.driverId }, { $inc: { totalDeliveries: 1 } });
      }
    } catch (_) {}

    await createNotification(
      order.userId,
      order.id,
      'Order Delivered Successfully',
      `Your order #${order.id} has been delivered. Enjoy your groceries!`
    );

    emitRealtimeEvent('order:updated', {
      orderId: order.id,
      storeId: order.storeId,
      orderStatus: 'DELIVERED',
      driverId: order.driverId
    });

    return res.json({
      success: true,
      message: 'Order successfully verified and marked as delivered.',
      deliveredAt: order.deliveredAt,
      order: sanitizeOrderForUser(order, req.user)
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/orders/:id/rider-location
router.patch('/:id/rider-location', authMiddleware, async (req, res) => {
  try {
    const { lat, lng, etaMinutes } = req.body;
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const order = await Order.findOne({ id: req.params.id });
    if (!order) return res.status(404).json({ error: 'Order not found' });

    const isAllowed = ['Admin', 'Super Admin'].includes(req.user.role)
      || (req.user.role === 'Delivery Partner' && (!order.driverId || order.driverId === req.user.id || order.deliveryPartnerId === req.user.id));
    if (!isAllowed) return res.status(403).json({ error: 'Forbidden.' });

    if (lat !== undefined && lng !== undefined) {
      order.riderLocation = {
        lat: Number(lat),
        lng: Number(lng),
        updatedAt: new Date()
      };
    }
    if (etaMinutes !== undefined) {
      order.etaMinutes = Math.max(0, Number(etaMinutes));
    }

    await order.save();

    emitRealtimeEvent('order:location', {
      orderId: order.id,
      riderLocation: order.riderLocation,
      etaMinutes: order.etaMinutes
    });

    return res.json({
      success: true,
      riderLocation: order.riderLocation,
      etaMinutes: order.etaMinutes
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
