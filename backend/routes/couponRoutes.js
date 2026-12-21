import express from 'express';
import Coupon from '../models/Coupon.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware, requireAdmin } from '../middleware/authMiddleware.js';

const router = express.Router();

export function calculateCouponDiscount(coupon, subtotal) {
  if (!coupon || !coupon.isActive) return { valid: false, error: 'Coupon is not active', discount: 0 };
  if (coupon.expiresAt && new Date(coupon.expiresAt).getTime() < Date.now()) {
    return { valid: false, error: 'Coupon has expired', discount: 0 };
  }
  const amount = Number(subtotal) || 0;
  if (amount < (coupon.minOrderAmount || 0)) {
    return {
      valid: false,
      error: `Add ₹${Math.ceil(coupon.minOrderAmount - amount)} more to use ${coupon.code} (min order ₹${coupon.minOrderAmount})`,
      discount: 0
    };
  }
  let discount = 0;
  if (coupon.discountType === 'PERCENT') {
    discount = Math.round((amount * coupon.discountValue) / 100);
    if (coupon.maxDiscount > 0 && discount > coupon.maxDiscount) {
      discount = coupon.maxDiscount;
    }
  } else {
    discount = Math.round(coupon.discountValue);
  }
  discount = Math.max(0, Math.min(discount, amount));
  return { valid: true, discount, coupon };
}

// GET /api/coupons (Public: active coupons for customer app)
router.get('/', async (req, res) => {
  try {
    if (!isMongoConnected) return res.json([]);
    const now = new Date();
    const coupons = await Coupon.find({
      isActive: true,
      $or: [{ expiresAt: null }, { expiresAt: { $gt: now } }]
    }).sort({ createdAt: -1 }).lean();
    res.json(coupons);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET /api/coupons/all (Admin: all coupons)
router.get('/all', authMiddleware, requireAdmin, async (req, res) => {
  try {
    if (!isMongoConnected) return res.json([]);
    const coupons = await Coupon.find().sort({ createdAt: -1 }).lean();
    res.json(coupons);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/coupons/validate (Validate a promo code against cart subtotal)
router.post('/validate', async (req, res) => {
  try {
    const { code, subtotal } = req.body;
    if (!code || typeof code !== 'string') {
      return res.status(400).json({ valid: false, error: 'Please enter a coupon code' });
    }
    if (!isMongoConnected) return res.status(503).json({ valid: false, error: 'Database unavailable' });

    const coupon = await Coupon.findOne({ code: code.trim().toUpperCase() }).lean();
    if (!coupon) {
      return res.status(404).json({ valid: false, error: 'Invalid coupon code' });
    }
    const result = calculateCouponDiscount(coupon, subtotal);
    if (!result.valid) {
      return res.status(400).json(result);
    }
    return res.json({
      valid: true,
      code: coupon.code,
      title: coupon.title,
      discount: result.discount,
      minOrderAmount: coupon.minOrderAmount
    });
  } catch (err) {
    res.status(500).json({ valid: false, error: err.message });
  }
});

// POST /api/coupons (Admin only)
router.post('/', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const { code, title, description, discountType, discountValue, maxDiscount, minOrderAmount, isActive, expiresAt } = req.body;
    if (!code || !title || !discountValue) {
      return res.status(400).json({ error: 'Code, title, and discount value are required' });
    }
    const normalizedCode = code.trim().toUpperCase().replace(/\s+/g, '');
    const existing = await Coupon.findOne({ code: normalizedCode });
    if (existing) return res.status(400).json({ error: `Coupon ${normalizedCode} already exists` });

    const created = await Coupon.create({
      id: `cpn_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      code: normalizedCode,
      title: title.trim(),
      description: (description || '').trim(),
      discountType: discountType === 'PERCENT' ? 'PERCENT' : 'FLAT',
      discountValue: Math.max(1, Number(discountValue) || 10),
      maxDiscount: Math.max(0, Number(maxDiscount) || 0),
      minOrderAmount: Math.max(0, Number(minOrderAmount) || 0),
      isActive: isActive !== false,
      expiresAt: expiresAt ? new Date(expiresAt) : null
    });
    res.status(201).json(created);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PUT /api/coupons/:id (Admin only)
router.put('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const { title, description, discountType, discountValue, maxDiscount, minOrderAmount, isActive, expiresAt } = req.body;
    const updateData = {};
    if (title !== undefined) updateData.title = title.trim();
    if (description !== undefined) updateData.description = description.trim();
    if (discountType !== undefined) updateData.discountType = discountType === 'PERCENT' ? 'PERCENT' : 'FLAT';
    if (discountValue !== undefined) updateData.discountValue = Math.max(1, Number(discountValue) || 1);
    if (maxDiscount !== undefined) updateData.maxDiscount = Math.max(0, Number(maxDiscount) || 0);
    if (minOrderAmount !== undefined) updateData.minOrderAmount = Math.max(0, Number(minOrderAmount) || 0);
    if (isActive !== undefined) updateData.isActive = Boolean(isActive);
    if (expiresAt !== undefined) updateData.expiresAt = expiresAt ? new Date(expiresAt) : null;

    const updated = await Coupon.findOneAndUpdate({ id: req.params.id }, { $set: updateData }, { new: true });
    if (!updated) return res.status(404).json({ error: 'Coupon not found' });
    res.json(updated);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE /api/coupons/:id (Admin only)
router.delete('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    await Coupon.deleteOne({ id: req.params.id });
    res.json({ message: 'Coupon deleted' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
