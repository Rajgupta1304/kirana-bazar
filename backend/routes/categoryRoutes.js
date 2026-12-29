import express from 'express';
import Category from '../models/Category.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware, requireAdmin } from '../middleware/authMiddleware.js';

const router = express.Router();

let memoryCategories = [
  { id: 'cat_1', name: 'Dairy, Bread & Egg', icon: '🥛', color: 'bg-blue-50 text-blue-700' },
  { id: 'cat_2', name: 'Fruits & Vegetables', icon: '🥦', color: 'bg-green-50 text-green-700' },
  { id: 'cat_3', name: 'Munchies & Snacks', icon: '🍿', color: 'bg-yellow-50 text-yellow-700' },
  { id: 'cat_4', name: 'Cold Drinks & Juices', icon: '🥤', color: 'bg-red-50 text-red-700' }
];

const LIGHTWEIGHT_CATEGORY_PIPELINE = [
  {
    $addFields: {
      image: {
        $cond: {
          if: {
            $and: [
              { $eq: [{ $type: '$image' }, 'string'] },
              {
                $or: [
                  { $eq: [{ $substrBytes: ['$image', 0, 5] }, 'data:'] },
                  { $gt: [{ $strLenBytes: '$image' }, 512] }
                ]
              }
            ]
          },
          then: {
            $concat: [
              '/api/categories/',
              '$id',
              '/image?v=',
              { $toString: { $ifNull: [{ $toLong: '$updatedAt' }, 1] } }
            ]
          },
          else: '$image'
        }
      }
    }
  }
];

import { getCachedImage, setCachedImage, sendCachedImage, invalidateCachedImage } from '../utils/imageCache.js';
import { translateTextInstant, autoTranslateGroceryText, hasCompleteTranslations } from '../utils/autoTranslate.js';

// GET /api/categories/:id/image
router.get('/:id/image', async (req, res) => {
  try {
    const cacheKey = `cat:${req.params.id}`;
    const cached = getCachedImage(cacheKey);
    if (cached) return sendCachedImage(req, res, cached);

    if (!isMongoConnected) return res.status(404).end();
    const cat = await Category.findOne({ id: req.params.id }).select('image').lean();
    if (!cat || !cat.image) return res.status(404).end();

    if (cat.image.startsWith('http://') || cat.image.startsWith('https://')) {
      return res.redirect(302, cat.image);
    }

    const match = cat.image.trim().match(/^data:([^;]+);base64,(.+)$/s);
    if (!match) return res.status(404).end();

    const buf = Buffer.from(match[2], 'base64');
    const entry = setCachedImage(cacheKey, buf, match[1]);
    if (entry) return sendCachedImage(req, res, entry);

    res.set('Content-Type', match[1]);
    res.set('Cache-Control', 'public, max-age=604800, immutable');
    return res.send(buf);
  } catch (err) {
    return res.status(500).end();
  }
});

// GET /api/categories
router.get('/', async (req, res) => {
  try {
    if (isMongoConnected) {
      const categories = await Category.aggregate(LIGHTWEIGHT_CATEGORY_PIPELINE);
      const enriched = categories.map(cat => {
        if (hasCompleteTranslations(cat.translations)) return cat;
        const tr = translateTextInstant(cat.name);
        autoTranslateGroceryText(cat.name)
          .then(fullTr => Category.updateOne({ id: cat.id }, { $set: { translations: fullTr } }).catch(() => {}))
          .catch(() => {});
        return { ...cat, translations: tr };
      });
      res.json(enriched);
    } else {
      res.json(memoryCategories.map(cat => ({
        ...cat,
        translations: cat.translations || translateTextInstant(cat.name)
      })));
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/categories (Admin only)
router.post('/', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const { name, icon, image } = req.body;
    if (!name) return res.status(400).json({ error: 'Name is required' });

    const generatedTranslations = await autoTranslateGroceryText(name.trim());
    const newCat = {
      id: 'cat_' + Date.now(),
      name: name.trim(),
      translations: generatedTranslations,
      icon: icon || '🛍️',
      image: typeof image === 'string' ? image.trim() : '',
      color: 'bg-emerald-50 text-emerald-700'
    };

    if (isMongoConnected) {
      const created = await Category.create(newCat);
      res.status(201).json(created);
    } else {
      memoryCategories.push(newCat);
      res.status(201).json(newCat);
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PUT /api/categories/:id (Admin only)
router.put('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const { name, icon, image } = req.body;
    const updateData = { updatedAt: new Date() };
    if (name !== undefined && String(name).trim()) {
      updateData.name = String(name).trim();
      updateData.translations = await autoTranslateGroceryText(updateData.name);
    }
    if (icon !== undefined) updateData.icon = icon || '🛍️';
    // Only overwrite image if caller explicitly sent a new data URI, external URL, or empty string (removal)
    // Ignore if caller sent back the existing `/api/categories/.../image` proxy URL unchanged
    if (image !== undefined && typeof image === 'string' && !image.startsWith('/api/categories/')) {
      updateData.image = image.trim();
    }

    if (isMongoConnected) {
      const updated = await Category.findOneAndUpdate(
        { id: req.params.id },
        { $set: updateData },
        { new: true }
      ).lean();
      if (!updated) return res.status(404).json({ error: 'Category not found' });

      if (updated.image && (updated.image.startsWith('data:') || updated.image.length > 512)) {
        updated.image = `/api/categories/${updated.id}/image?v=${new Date(updated.updatedAt || Date.now()).getTime()}`;
      }
      return res.json(updated);
    } else {
      const idx = memoryCategories.findIndex(c => c.id === req.params.id);
      if (idx === -1) return res.status(404).json({ error: 'Category not found' });
      memoryCategories[idx] = { ...memoryCategories[idx], ...updateData };
      return res.json(memoryCategories[idx]);
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE /api/categories/:id (Admin only)
router.delete('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    if (isMongoConnected) {
      await Category.deleteOne({ id: req.params.id });
    } else {
      memoryCategories = memoryCategories.filter(c => c.id !== req.params.id);
    }
    res.json({ message: 'Category deleted' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
