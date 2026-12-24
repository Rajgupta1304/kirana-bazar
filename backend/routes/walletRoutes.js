import express from 'express';
import User from '../models/User.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware, requireAdmin } from '../middleware/authMiddleware.js';

const router = express.Router();

// GET /api/wallet (Authenticated user's real Kirana Cash balance & transaction history)
router.get('/', authMiddleware, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const user = await User.findOne({ id: req.user.id }).select('walletBalance walletTransactions').lean();
    if (!user) return res.status(404).json({ error: 'User not found' });

    const transactions = (user.walletTransactions || [])
      .slice()
      .sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt))
      .slice(0, 50);

    return res.json({
      walletBalance: Number(user.walletBalance || 0),
      transactions
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/wallet/topup (Add Kirana Cash to authenticated user's wallet)
router.post('/topup', authMiddleware, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const amount = Math.round(Number(req.body.amount));
    if (!Number.isFinite(amount) || amount < 10 || amount > 10000) {
      return res.status(400).json({ error: 'Top-up amount must be between ₹10 and ₹10,000.' });
    }

    const txn = {
      id: `wtx_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      type: 'CREDIT',
      amount,
      description: req.body.description || 'Added to Kirana Cash Wallet',
      orderId: '',
      createdAt: new Date()
    };

    const updated = await User.findOneAndUpdate(
      { id: req.user.id },
      {
        $inc: { walletBalance: amount },
        $push: { walletTransactions: { $each: [txn], $slice: -100 } }
      },
      { new: true }
    ).select('walletBalance walletTransactions').lean();

    if (!updated) return res.status(404).json({ error: 'User not found' });

    const transactions = (updated.walletTransactions || [])
      .slice()
      .sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt))
      .slice(0, 50);

    return res.json({
      success: true,
      walletBalance: Number(updated.walletBalance || 0),
      transaction: txn,
      transactions
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/wallet/admin-adjust (Admin only: credit or debit any customer wallet)
router.post('/admin-adjust', authMiddleware, requireAdmin, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const { userId, type = 'CREDIT', amount, description } = req.body;
    const amt = Math.round(Number(amount));
    if (!userId || !Number.isFinite(amt) || amt <= 0) {
      return res.status(400).json({ error: 'Valid userId and positive amount are required.' });
    }
    const isDebit = String(type).toUpperCase() === 'DEBIT';
    const txn = {
      id: `wtx_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      type: isDebit ? 'DEBIT' : 'CREDIT',
      amount: amt,
      description: description || (isDebit ? 'Admin wallet adjustment (debit)' : 'Kirana Cash reward / refund'),
      orderId: '',
      createdAt: new Date()
    };

    const query = isDebit ? { id: userId, walletBalance: { $gte: amt } } : { id: userId };
    const updated = await User.findOneAndUpdate(
      query,
      {
        $inc: { walletBalance: isDebit ? -amt : amt },
        $push: { walletTransactions: { $each: [txn], $slice: -100 } }
      },
      { new: true }
    ).select('id name walletBalance').lean();

    if (!updated) return res.status(400).json({ error: isDebit ? 'User not found or insufficient balance' : 'User not found' });
    return res.json({ success: true, user: updated, transaction: txn });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
