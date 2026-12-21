import mongoose from 'mongoose';

const couponSchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  code: { type: String, required: true, unique: true, uppercase: true, trim: true },
  title: { type: String, required: true },
  description: { type: String, default: '' },
  discountType: { type: String, enum: ['FLAT', 'PERCENT'], default: 'FLAT' },
  discountValue: { type: Number, required: true, min: 1 },
  maxDiscount: { type: Number, default: 0 },
  minOrderAmount: { type: Number, default: 0 },
  isActive: { type: Boolean, default: true },
  usageCount: { type: Number, default: 0 },
  expiresAt: { type: Date, default: null },
  createdAt: { type: Date, default: Date.now }
});

export default mongoose.models.Coupon || mongoose.model('Coupon', couponSchema);
