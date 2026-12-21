import express from 'express';
import Driver from '../models/Driver.js';
import { authMiddleware, requireShopkeeper } from '../middleware/authMiddleware.js';

const router = express.Router();

// GET all drivers (Shopkeeper / Admin only)
router.get('/', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { shopkeeperId } = req.query;
    let query = {};
    if (shopkeeperId) {
      query = { $or: [{ shopkeeperId }, { shopkeeperId: '' }, { shopkeeperId: { $exists: false } }] };
    }
    const drivers = await Driver.find(query).sort({ _id: -1 });
    res.json(drivers);
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

// POST new driver (Shopkeeper / Admin only)
router.post('/', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { name, phone, vehicle, status, shopkeeperId, shopkeeperName } = req.body;
    const newDriver = new Driver({
      id: 'drv_' + Date.now() + '_' + Math.floor(Math.random() * 1000),
      name,
      phone,
      vehicle: vehicle || 'EV Scooter',
      rating: 4.9,
      totalDeliveries: 0,
      status: status || 'Available',
      shopkeeperId: shopkeeperId || '',
      shopkeeperName: shopkeeperName || ''
    });
    await newDriver.save();
    res.status(201).json(newDriver);
  } catch (e) {
    res.status(400).json({ error: e.message });
  }
});

// PATCH update driver status (Shopkeeper / Admin only)
router.patch('/:id/status', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { status } = req.body;
    const driver = await Driver.findOneAndUpdate(
      { id: req.params.id },
      { status },
      { new: true, runValidators: true }
    );
    if (!driver) return res.status(404).json({ error: 'Driver not found' });
    res.json(driver);
  } catch (e) {
    res.status(400).json({ error: e.message });
  }
});

// DELETE driver (Shopkeeper / Admin only)
router.delete('/:id', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const driver = await Driver.findOneAndDelete({ id: req.params.id });
    if (!driver) return res.status(404).json({ error: 'Driver not found' });
    res.json({ message: 'Driver deleted successfully' });
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

export default router;
