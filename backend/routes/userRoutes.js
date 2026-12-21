import express from 'express';
import mongoose from 'mongoose';
import User from '../models/User.js';
import Store from '../models/Store.js';
import StoreStaff from '../models/StoreStaff.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware, requireAdmin, requireShopkeeper } from '../middleware/authMiddleware.js';
import { hashPassword } from '../utils/password.js';

const router = express.Router();

// GET /api/users (Admin & Shopkeeper only; passwords excluded)
router.get('/', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }
    const query = ['Admin', 'Super Admin'].includes(req.user.role)
      ? {}
      : { role: 'Delivery Partner' };
    const users = await User.find(query).select('-password').sort({ createdAt: -1 });
    res.json(users);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/users (Create User / Shopkeeper / Rider)
router.post('/', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { name, email, phone, password, role, shopName, address, storeId, vehicle, status } = req.body;
    if (!name || !email || !phone || !password) {
      return res.status(400).json({ error: 'Name, email, phone, and password are required.' });
    }

    const isAdminCaller = ['Admin', 'Super Admin'].includes(req.user.role);
    const allowedRoles = isAdminCaller
      ? ['Customer', 'Shopkeeper', 'Store Manager', 'Admin', 'Delivery Partner']
      : ['Delivery Partner'];
    const assignedRole = allowedRoles.includes(role) ? role : (isAdminCaller ? 'Customer' : 'Delivery Partner');
    const userId = (assignedRole === 'Shopkeeper' ? 'shop_' : assignedRole === 'Delivery Partner' ? 'rider_' : 'usr_') + Date.now() + '_' + Math.floor(Math.random() * 1000);
    
    const newUserObj = {
      id: userId,
      name: name.trim(),
      email: email.trim().toLowerCase(),
      phone: phone.trim(),
      password: hashPassword(password),
      address: typeof address === 'string' ? address.trim() : '',
      shopName: typeof shopName === 'string' ? shopName.trim() : '',
      role: assignedRole,
      status: status || (assignedRole === 'Delivery Partner' ? 'Available' : 'Active'),
      vehicle: vehicle || 'EV Scooter',
      createdAt: new Date()
    };

    if (isMongoConnected) {
      const existing = await User.findOne({
        $or: [{ email: email.toLowerCase() }, { phone }]
      });
      if (existing) {
        return res.status(400).json({ error: 'User with this email or phone already exists.' });
      }
      
      const created = await User.create(newUserObj);

      // If creating a Shopkeeper, also initialize their Store and StoreStaff mappings!
      if (assignedRole === 'Shopkeeper') {
        let targetStoreId = storeId;
        
        if (!targetStoreId || targetStoreId === 'NEW') {
          targetStoreId = 'store_' + Date.now();
          await Store.create({
            id: targetStoreId,
            name: shopName || `${name}'s Kirana Store`,
            managerId: userId, // legacy link
            address: typeof address === 'string' && address ? address : 'Shop 14, Main Market, Sector 15',
            status: 'ACTIVE'
          });
        }

        await StoreStaff.create({
          id: 'staff_' + Date.now(),
          userId: userId,
          storeId: targetStoreId,
          role: 'STORE_MANAGER'
        });
      }

      return res.status(201).json(created);
    } else {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/users/:id (Profile update — self or Admin)
router.patch('/:id', authMiddleware, async (req, res) => {
  try {
    const isAdminCaller = ['Admin', 'Super Admin'].includes(req.user.role);
    if (!isAdminCaller && req.user.id !== req.params.id) {
      return res.status(403).json({ error: 'Forbidden. You can only update your own profile.' });
    }

    const { name, phone, address, savedAddresses, profileImage } = req.body;
    const updateData = {};
    if (name !== undefined) updateData.name = name;
    if (phone !== undefined) updateData.phone = phone;
    if (address !== undefined) updateData.address = address;
    if (Array.isArray(savedAddresses)) updateData.savedAddresses = savedAddresses;
    if (profileImage !== undefined) updateData.profileImage = profileImage;

    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }

    const isObjectId = mongoose.Types.ObjectId.isValid(req.params.id);
    const query = isObjectId
      ? { $or: [{ id: req.params.id }, { _id: req.params.id }, { email: req.params.id }] }
      : { $or: [{ id: req.params.id }, { email: req.params.id }] };

    const updated = await User.findOneAndUpdate(
      query,
      { $set: updateData },
      { new: true }
    );
    if (updated) {
      return res.json(updated);
    }
    return res.status(404).json({ error: 'User not found in database' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/users/:id/status (Admin/Shopkeeper or Rider toggling own duty status)
router.patch('/:id/status', authMiddleware, async (req, res) => {
  try {
    const { status } = req.body;
    const isStaff = ['Admin', 'Super Admin', 'Shopkeeper', 'Store Manager'].includes(req.user.role);
    const isSelfRider = req.user.role === 'Delivery Partner' && req.user.id === req.params.id && ['Available', 'Offline', 'On Delivery'].includes(status);
    if (!isStaff && !isSelfRider) {
      return res.status(403).json({ error: 'Forbidden.' });
    }
    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }

    const updated = await User.findOneAndUpdate(
      { id: req.params.id },
      { status },
      { new: true }
    );
    if (!updated) return res.status(404).json({ error: 'User not found in database' });
    return res.json(updated);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/users/:id/role (Admin only)
router.patch('/:id/role', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const { role } = req.body;
    if (!['Customer', 'Admin', 'Super Admin', 'Shopkeeper', 'Store Manager', 'Delivery Partner'].includes(role)) {
      return res.status(400).json({ error: 'Invalid role specified' });
    }

    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }

    const updated = await User.findOneAndUpdate(
      { id: req.params.id },
      { role },
      { new: true }
    );
    if (!updated) return res.status(404).json({ error: 'User not found in database' });
    return res.json(updated);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE /api/users/:id (Admin only)
router.delete('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }

    const deleted = await User.findOneAndDelete({ id: req.params.id });
    if (!deleted) return res.status(404).json({ error: 'User not found in database' });
    return res.json({ message: 'User deleted successfully' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
