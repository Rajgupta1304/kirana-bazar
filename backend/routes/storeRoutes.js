import express from 'express';
import Store from '../models/Store.js';
import StoreStaff from '../models/StoreStaff.js';
import User from '../models/User.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware, requireAdmin, requireShopkeeper } from '../middleware/authMiddleware.js';

const router = express.Router();

// GET /api/stores (Public: active stores for customer & portal)
router.get('/', async (req, res) => {
  try {
    if (!isMongoConnected) return res.json([]);
    const stores = await Store.find().sort({ createdAt: -1 });
    res.json(stores);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/stores (Admin only)
router.post('/', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const { name, address, active } = req.body;
    if (!name || !address) return res.status(400).json({ error: 'Name and address required' });
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const newStore = await Store.create({
      id: 'store_' + Date.now() + '_' + Math.floor(Math.random() * 1000),
      name: name.trim(),
      managerId: 'system',
      address: address,
      active: active !== undefined ? active : true
    });
    res.status(201).json(newStore);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/stores/:id (Admin only)
router.patch('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const { name, address, active } = req.body;
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });

    const updateData = {};
    if (name !== undefined) updateData.name = name;
    if (address !== undefined) updateData.address = address;
    if (active !== undefined) updateData.active = active;

    const updated = await Store.findOneAndUpdate(
      { id: req.params.id },
      { $set: updateData },
      { new: true }
    );
    if (!updated) return res.status(404).json({ error: 'Store not found' });
    res.json(updated);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET /api/stores/:id/staff (Shopkeeper / Admin only)
router.get('/:id/staff', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const staffMappings = await StoreStaff.find({ storeId: req.params.id, status: 'ACTIVE' });
    const userIds = staffMappings.map(s => s.userId);
    const users = await User.find({ id: { $in: userIds } }).select('id name email phone role status');

    const mapped = users.map(u => {
      const mapping = staffMappings.find(s => s.userId === u.id);
      return {
        ...u.toObject(),
        storeRole: mapping?.role || 'STAFF'
      };
    });
    res.json(mapped);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
