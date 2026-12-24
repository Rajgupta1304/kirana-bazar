import mongoose from 'mongoose';

const userSchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  name: { type: String, required: true },
  email: { type: String, required: true, unique: true },
  phone: { type: String, required: true },
  password: { type: String, required: true },
  role: { type: String, enum: ['Customer', 'Admin', 'Super Admin', 'Shopkeeper', 'Store Manager', 'Delivery Partner'], default: 'Customer' },
  status: { type: String, enum: ['Active', 'Blocked', 'Available', 'On Delivery', 'Offline'], default: 'Active' },
  shopName: { type: String, default: '' },
  address: { type: String, default: '' },
  savedAddresses: [{
    label: { type: String, default: 'Home' },
    address: { type: String, required: true },
    isDefault: { type: Boolean, default: false }
  }],
  walletBalance: { type: Number, default: 0, min: 0 },
  walletTransactions: [{
    id: { type: String, required: true },
    type: { type: String, enum: ['CREDIT', 'DEBIT'], required: true },
    amount: { type: Number, required: true },
    description: { type: String, default: '' },
    orderId: { type: String, default: '' },
    createdAt: { type: Date, default: Date.now }
  }],
  profileImage: { type: String, default: '' },
  vehicle: { type: String, default: 'EV Scooter' },
  rating: { type: Number, default: 4.9 },
  totalDeliveries: { type: Number, default: 0 },
  createdAt: { type: Date, default: Date.now }
});

userSchema.set('toJSON', {
  transform: (_, ret) => {
    delete ret.password;
    return ret;
  }
});

export default mongoose.models.User || mongoose.model('User', userSchema);
