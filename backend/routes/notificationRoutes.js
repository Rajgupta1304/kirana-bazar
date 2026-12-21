import express from 'express';
import mongoose from 'mongoose';
import Notification from '../models/Notification.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware } from '../middleware/authMiddleware.js';

const router = express.Router();
const memoryNotifications = [];

export const createNotification = async (userId, orderId, title, message) => {
  // Support both positional (userId, orderId, title, message) and object ({ userId, orderId, title, message })
  let payload;
  if (userId && typeof userId === 'object') {
    payload = {
      userId: userId.userId || 'admin_1',
      orderId: userId.orderId || '',
      title: userId.title || 'Notification',
      message: userId.message || '',
      isRead: false,
      createdAt: new Date()
    };
  } else {
    payload = {
      userId: userId || 'admin_1',
      orderId: orderId || '',
      title: title || 'Notification',
      message: message || '',
      isRead: false,
      createdAt: new Date()
    };
  }
  
  if (isMongoConnected) {
    try {
      await Notification.create(payload);
    } catch(err) {
      console.error('Failed to save notification', err);
    }
  } else {
    payload._id = Math.random().toString(36).substr(2, 9);
    memoryNotifications.unshift(payload);
  }
};

// GET /api/notifications (Authenticated: own notifications, or Admin may query userId)
router.get('/', authMiddleware, async (req, res) => {
  try {
    const isAdmin = ['Admin', 'Super Admin'].includes(req.user.role);
    const targetUserId = (isAdmin && req.query.userId) ? req.query.userId : req.user.id;
    if (!targetUserId) return res.status(400).json({ error: 'userId is required' });

    if (isMongoConnected) {
      const notifs = await Notification.find({ userId: targetUserId }).sort({ createdAt: -1 }).limit(50);
      return res.json(notifs);
    } else {
      const notifs = memoryNotifications.filter(n => n.userId === targetUserId);
      return res.json(notifs);
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PUT /api/notifications/:id/read (Authenticated)
router.put('/:id/read', authMiddleware, async (req, res) => {
  try {
    if (isMongoConnected) {
      if (!mongoose.Types.ObjectId.isValid(req.params.id)) {
        return res.status(400).json({ error: 'Invalid notification ID' });
      }
      const filter = ['Admin', 'Super Admin'].includes(req.user.role)
        ? { _id: req.params.id }
        : { _id: req.params.id, userId: req.user.id };
      const updated = await Notification.findOneAndUpdate(filter, { isRead: true }, { new: true });
      if (!updated) return res.status(404).json({ error: 'Notification not found' });
      return res.json(updated);
    } else {
      const notif = memoryNotifications.find(n => n._id === req.params.id);
      if (notif) {
        notif.isRead = true;
        return res.json(notif);
      }
      return res.status(404).json({ error: 'Notification not found' });
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
