import mongoose from 'mongoose';

const categorySchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  name: { type: String, required: true },
  icon: { type: String, default: '🛍️' },
  image: { type: String, default: '' },
  color: { type: String, default: 'bg-emerald-50 text-emerald-700' },
  translations: {
    hi: { type: String, default: '' },
    bho: { type: String, default: '' },
    mr: { type: String, default: '' },
    bn: { type: String, default: '' }
  },
  updatedAt: { type: Date, default: Date.now }
});

export default mongoose.models.Category || mongoose.model('Category', categorySchema);
