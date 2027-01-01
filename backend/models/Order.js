import mongoose from 'mongoose';

const orderItemSchema = new mongoose.Schema({
  productId: { type: String, required: true },
  name: { type: String, required: true },
  quantity: { type: Number, required: true },
  unitPrice: { type: Number, required: true },
  total: { type: Number, required: true },
  unit: { type: String, default: '' },
  mrp: { type: Number, default: 0 },
  hsnCode: { type: String, default: '' },
  gstRate: { type: Number, default: null },
  upc: { type: String, default: '' },
  // Keeping id and price temporarily for backwards compatibility with Flutter models
  id: { type: String },
  price: { type: Number }
});

const orderSchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  userId: { type: String, default: 'guest' },
  customerName: { type: String, required: true },
  customerPhone: { type: String, required: true },
  address: { type: String, required: true },
  items: [orderItemSchema],
  totalAmount: { type: Number, required: true },
  deliveryFee: { type: Number, default: 0 },
  tip: { type: Number, default: 0 },
  couponCode: { type: String, default: '' },
  discountAmount: { type: Number, default: 0 },
  walletUsed: { type: Number, default: 0 },
  deliveryInstructions: { type: String, default: '' },
  cancelReason: { type: String, default: '' },
  grandTotal: { type: Number, required: true },
  paymentMethod: { type: String, enum: ['UPI', 'Card', 'COD', 'WALLET'], default: 'COD' },
  paymentStatus: { type: String, enum: ['PENDING', 'COD_PENDING', 'SUCCESS', 'FAILED', 'REFUNDED'], default: 'PENDING' },
  orderStatus: { 
    type: String, 
    enum: ['PLACED', 'CONFIRMED', 'PICKING', 'PACKED', 'READY_FOR_PICKUP', 'ASSIGNED_TO_RIDER', 'PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED', 'CANCELLED'], 
    default: 'PLACED' 
  },
  // Deprecated fields, keeping temporarily so existing app doesn't immediately crash
  status: { type: String, default: 'PENDING' },
  driverId: { type: String, default: null },
  driverName: { type: String, default: 'Assigning soon' },
  driverPhone: { type: String, default: '' },
  shopkeeperId: { type: String, default: '' },
  
  storeId: { type: String, required: true },
  deliveryTaskId: { type: String, default: null },
  deliveryPartnerId: { type: String, default: null },
  estimatedDeliveryMins: { type: Number, default: 10 },
  etaMinutes: { type: Number, default: 12 },
  deliveryOtp: { type: String, default: null },
  deliveryOtpExpiresAt: { type: Date, default: null },
  deliveredAt: { type: Date, default: null },
  invoiceNumber: { type: String, default: '' },
  invoiceGeneratedAt: { type: Date, default: null },
  invoiceGeneratedBy: { type: String, default: '' },
  handoverWithInvoice: { type: Boolean, default: false },
  riderLocation: {
    lat: { type: Number, default: null },
    lng: { type: Number, default: null },
    updatedAt: { type: Date, default: null }
  },
  createdAt: { type: Date, default: Date.now }
});

export default mongoose.models.Order || mongoose.model('Order', orderSchema);
