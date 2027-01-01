import mongoose from 'mongoose';

const storeSchema = new mongoose.Schema({
  id: { type: String, required: true, unique: true },
  name: { type: String, required: true },
  managerId: { type: String, required: true }, // The shopkeeper user ID
  address: { type: String, required: true },
  legalName: { type: String, default: 'KIRANA BAZAR COMMERCE PRIVATE LIMITED' },
  gstin: { type: String, default: '06AAFCK9846E1ZF' },
  fssai: { type: String, default: '10826005001354' },
  cin: { type: String, default: 'U74140HR2024PTC055568' },
  pan: { type: String, default: 'AAFCK9846E' },
  state: { type: String, default: 'Haryana' },
  pincode: { type: String, default: '122001' },
  phone: { type: String, default: '' },
  location: {
    lat: { type: Number, required: true, default: 0 },
    lng: { type: Number, required: true, default: 0 }
  },
  active: { type: Boolean, default: true }
}, { timestamps: true });

export default mongoose.models.Store || mongoose.model('Store', storeSchema);
