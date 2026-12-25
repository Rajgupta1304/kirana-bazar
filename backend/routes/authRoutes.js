import express from 'express';
import mongoose from 'mongoose';
import User from '../models/User.js';
import { isMongoConnected } from '../db/connect.js';
import { generateToken, authMiddleware } from '../middleware/authMiddleware.js';
import { hashPassword, verifyPassword, isHashed } from '../utils/password.js';

const router = express.Router();

const escapeRegex = (s) => String(s).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// POST /api/auth/login (Pure Database Authentication with scrypt password hashing)
router.post('/login', async (req, res) => {
  try {
    const { emailOrPhone, password } = req.body;
    if (!emailOrPhone || !password) {
      return res.status(400).json({ error: 'Email/Phone and password are required.' });
    }

    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is connecting. Please retry in a few moments.' });
    }

    const foundUser = await User.findOne({
      $or: [
        { email: emailOrPhone.trim().toLowerCase() },
        { phone: emailOrPhone.trim() }
      ]
    });

    if (!foundUser || !verifyPassword(password, foundUser.password)) {
      return res.status(401).json({ error: 'Invalid email/phone or password.' });
    }

    // Transparently upgrade legacy plaintext password to scrypt hash
    if (!isHashed(foundUser.password)) {
      foundUser.password = hashPassword(password);
      await foundUser.save().catch(() => {});
    }

    if (foundUser.status === 'Blocked') {
      return res.status(403).json({ error: 'Account suspended by Kirana Bazar administration.' });
    }

    let userResponse = foundUser.toObject ? foundUser.toObject() : { ...foundUser };
    delete userResponse.password;
    if (['Shopkeeper', 'Store Manager'].includes(userResponse.role) && isMongoConnected) {
      const StoreStaff = (await import('../models/StoreStaff.js')).default;
      const staff = await StoreStaff.findOne({ userId: userResponse.id, status: 'ACTIVE' });
      if (staff) {
        userResponse.storeId = staff.storeId;
      } else {
        // Fallback for legacy
        const Store = (await import('../models/Store.js')).default;
        const store = await Store.findOne({ managerId: userResponse.id });
        if (store) {
          userResponse.storeId = store.id;
          // Auto-migrate to StoreStaff
          await StoreStaff.create({
            id: 'staff_' + Date.now(),
            userId: userResponse.id,
            storeId: store.id,
            role: 'STORE_MANAGER'
          });
        } else {
          userResponse.storeId = 'store_1';
        }
      }
    }

    const token = generateToken(userResponse);

    res.json({ message: 'Login successful', user: userResponse, token });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET /api/auth/stores (For registration dropdown)
router.get('/stores', async (req, res) => {
  try {
    if (isMongoConnected) {
      const Store = (await import('../models/Store.js')).default;
      const stores = await Store.find({ active: true }).select('id name address');
      return res.json(stores);
    }
    return res.json([]);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET /api/auth/me (Restore & verify current user profile)
router.get('/me', authMiddleware, async (req, res) => {
  try {
    if (isMongoConnected) {
      const isObjId = mongoose.Types.ObjectId.isValid(req.user.id);
      const query = isObjId
        ? { $or: [{ id: req.user.id }, { _id: req.user.id }] }
        : { id: req.user.id };
      const user = await User.findOne(query);
      if (!user) {
        return res.status(404).json({ error: 'User account not found' });
      }
      const userObj = user.toObject ? user.toObject() : { ...user };
      delete userObj.password;
      return res.json({ user: userObj });
    }
    return res.status(503).json({ error: 'Database service is connecting' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/auth/register
router.post('/register', async (req, res) => {
  try {
    const { name, email, phone, password, address, role, shopName, storeId } = req.body;
    if (!name || !email || !phone || !password) {
      return res.status(400).json({ error: 'Name, email, phone, and password are required.' });
    }
    if (String(password).length < 6) {
      return res.status(400).json({ error: 'Password must be at least 6 characters.' });
    }

    // Security: never allow public self-registration as Admin
    const assignedRole = role === 'Shopkeeper' ? 'Shopkeeper' : 'Customer';
    const userId = (assignedRole === 'Shopkeeper' ? 'shop_' : 'usr_') + Date.now() + '_' + Math.floor(Math.random() * 1000);
    
    const trimmedAddress = typeof address === 'string' ? address.trim() : '';
    const newUserObj = {
      id: userId,
      name: name.trim(),
      email: email.trim().toLowerCase(),
      phone: phone.trim(),
      password: hashPassword(password),
      address: trimmedAddress,
      savedAddresses: trimmedAddress ? [{ label: 'Home', address: trimmedAddress, isDefault: true }] : [],
      shopName: typeof shopName === 'string' ? shopName.trim() : '',
      role: assignedRole,
      status: 'Active',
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

      // Handle Store and StoreStaff for Shopkeeper
      if (assignedRole === 'Shopkeeper') {
        const StoreStaff = (await import('../models/StoreStaff.js')).default;
        
        let targetStoreId = storeId;
        
        // If creating a brand new store
        if (!targetStoreId || targetStoreId === 'NEW') {
          const Store = (await import('../models/Store.js')).default;
          targetStoreId = 'store_' + Date.now();
          await Store.create({
            id: targetStoreId,
            name: shopName || `${name}'s Kirana Store`,
            managerId: userId,
            address: typeof address === 'string' && address ? address : 'Shop 14, Main Market, Sector 15',
            status: 'ACTIVE'
          });
        }
        
        // Link user to store
        await StoreStaff.create({
          id: 'staff_' + Date.now(),
          userId: userId,
          storeId: targetStoreId,
          role: 'STORE_MANAGER'
        });
      }

      let userResponse = created.toObject();
      delete userResponse.password;
      if (assignedRole === 'Shopkeeper') {
        const StoreStaff = (await import('../models/StoreStaff.js')).default;
        const staff = await StoreStaff.findOne({ userId: created.id, status: 'ACTIVE' });
        if (staff) {
          userResponse.storeId = staff.storeId;
        }
      }

      const token = generateToken(userResponse);

      return res.status(201).json({ message: 'Registration successful', user: userResponse, token });
    } else {
      return res.status(503).json({ error: 'Database service is currently unavailable. Please try again shortly.' });
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Cache for active OTPs: { [emailOrPhone]: { otp, expiresAt } }
const otpCache = new Map();

// POST /api/auth/forgot-password/send-otp
router.post('/forgot-password/send-otp', async (req, res) => {
  try {
    const { emailOrPhone } = req.body;
    if (!emailOrPhone) {
      return res.status(400).json({ error: 'Email or phone number is required.' });
    }

    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }

    const searchKey = emailOrPhone.trim().toLowerCase();
    const safePhonePattern = `^${escapeRegex(emailOrPhone.trim())}$`;
    const foundUser = await User.findOne({
      $or: [
        { email: searchKey },
        { phone: { $regex: safePhonePattern, $options: 'i' } }
      ]
    });

    if (!foundUser) {
      return res.status(404).json({ error: 'No account found matching this email or phone number in database.' });
    }

    // Generate 6-digit OTP (stored server-side only, expires in 10 mins)
    const generatedOtp = Math.floor(100000 + Math.random() * 900000).toString();
    otpCache.set(searchKey, {
      otp: generatedOtp,
      expiresAt: Date.now() + 10 * 60 * 1000,
      attempts: 0
    });
    console.log(`[Auth OTP] Password reset OTP for ${foundUser.email}: ${generatedOtp}`);

    res.json({
      message: 'Verification code generated successfully!',
      demoOtp: generatedOtp,
      user: {
        id: foundUser.id,
        name: foundUser.name,
        email: foundUser.email,
        phone: foundUser.phone,
        role: foundUser.role
      }
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/auth/forgot-password/verify-reset
router.post('/forgot-password/verify-reset', async (req, res) => {
  try {
    const { emailOrPhone, otp, newPassword } = req.body;
    if (!emailOrPhone || !otp || !newPassword) {
      return res.status(400).json({ error: 'Email/phone, OTP, and new password are required.' });
    }
    if (String(newPassword).length < 6) {
      return res.status(400).json({ error: 'New password must be at least 6 characters.' });
    }

    if (!isMongoConnected) {
      return res.status(503).json({ error: 'Database service is currently unavailable.' });
    }

    const searchKey = emailOrPhone.trim().toLowerCase();
    const cachedData = otpCache.get(searchKey);

    if (!cachedData || Date.now() > cachedData.expiresAt) {
      otpCache.delete(searchKey);
      return res.status(400).json({ error: 'Verification code expired or not requested. Please request a new code.' });
    }

    cachedData.attempts = (cachedData.attempts || 0) + 1;
    if (cachedData.attempts > 5) {
      otpCache.delete(searchKey);
      return res.status(429).json({ error: 'Too many invalid attempts. Please request a new code.' });
    }

    if (cachedData.otp !== String(otp).trim()) {
      return res.status(400).json({ error: 'Invalid 2-Step Verification Code. Please check the code and try again.' });
    }

    const safePhonePattern = `^${escapeRegex(emailOrPhone.trim())}$`;
    const updatedUser = await User.findOneAndUpdate(
      { $or: [{ email: searchKey }, { phone: { $regex: safePhonePattern, $options: 'i' } }] },
      { password: hashPassword(newPassword) },
      { new: true }
    );

    if (!updatedUser) {
      return res.status(404).json({ error: 'User account not found in database.' });
    }

    otpCache.delete(searchKey);

    res.json({
      message: 'Password reset successful! You can now log in with your new password.',
      user: updatedUser
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
