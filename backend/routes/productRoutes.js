import express from 'express';
import Product from '../models/Product.js';
import StoreInventory from '../models/StoreInventory.js';
import StoreStaff from '../models/StoreStaff.js';
import PriceChangeRequest from '../models/PriceChangeRequest.js';
import Store from '../models/Store.js';
import { isMongoConnected } from '../db/connect.js';
import { authMiddleware, requireShopkeeper, requireAdmin } from '../middleware/authMiddleware.js';

const router = express.Router();

let memoryProducts = [
  {
    id: 'prod_1',
    name: 'Amul Taaza Toned Fresh Milk',
    categoryId: 'cat_1',
    categoryName: 'Dairy, Bread & Egg',
    unit: '500 ml',
    price: 27,
    mrp: 30,
    stock: 43,
    image: 'https://images.unsplash.com/photo-1550583724-b2692b85b150?auto=format&fit=crop&w=400&q=80',
    description: 'Pasteurized toned milk packed with essentials calcium and protein.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_2',
    name: 'Harvest Gold White Bread',
    categoryId: 'cat_1',
    categoryName: 'Dairy, Bread & Egg',
    unit: '400 g',
    price: 45,
    mrp: 50,
    stock: 30,
    image: 'https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=400&q=80',
    description: 'Soft, freshly baked white bread slices.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_3',
    name: 'Farm Fresh Organic Eggs (6 Pcs)',
    categoryId: 'cat_1',
    categoryName: 'Dairy, Bread & Egg',
    unit: '6 units',
    price: 64,
    mrp: 75,
    stock: 22,
    image: 'https://images.unsplash.com/photo-1516467508483-a7212febe31a?auto=format&fit=crop&w=400&q=80',
    description: 'Rich in protein, farm fresh brown eggs.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_4',
    name: 'Fresh Hydroponic Tomatoes',
    categoryId: 'cat_2',
    categoryName: 'Fruits & Vegetables',
    unit: '500 g',
    price: 32,
    mrp: 40,
    stock: 17,
    image: 'https://images.unsplash.com/photo-1592924357228-91a4daadcfea?auto=format&fit=crop&w=400&q=80',
    description: 'Juicy, plump red tomatoes directly sourced from local sustainable farms.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_5',
    name: 'Crisp Green Farm Broccoli',
    categoryId: 'cat_2',
    categoryName: 'Fruits & Vegetables',
    unit: '1 pc (approx 350g)',
    price: 79,
    mrp: 99,
    stock: 15,
    image: 'https://images.unsplash.com/photo-1459411621453-7b03977f4bfc?auto=format&fit=crop&w=400&q=80',
    description: 'Nutrient-rich fresh green broccoli head.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_6',
    name: "Lay's India's Magic Masala Chips",
    categoryId: 'cat_3',
    categoryName: 'Munchies & Snacks',
    unit: '115 g',
    price: 50,
    mrp: 50,
    stock: 52,
    image: 'https://images.unsplash.com/photo-1566478989037-eec170784d0b?auto=format&fit=crop&w=400&q=80',
    description: 'Crunchy potato chips seasoned with aromatic Indian spices.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_7',
    name: 'Doritos Nacho Cheese Tortilla',
    categoryId: 'cat_3',
    categoryName: 'Munchies & Snacks',
    unit: '150 g',
    price: 85,
    mrp: 90,
    stock: 39,
    image: 'https://images.unsplash.com/photo-1528751014936-863e6e7a319c?auto=format&fit=crop&w=400&q=80',
    description: 'Bold cheesy crunch made from real corn.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_8',
    name: 'Coca-Cola Zero Sugar Can',
    categoryId: 'cat_4',
    categoryName: 'Cold Drinks & Juices',
    unit: '300 ml',
    price: 40,
    mrp: 40,
    stock: 55,
    image: 'https://images.unsplash.com/photo-1622483767028-3f66f32aef97?auto=format&fit=crop&w=400&q=80',
    description: 'Chilled sparkling soft drink with zero sugar and maximum refreshment.',
    inStore: true,
    storeId: 'store_1'
  },
  {
    id: 'prod_1787675778746',
    name: 'Dal',
    categoryId: 'cat_7',
    categoryName: 'Atta, Rice & Dal',
    unit: '500 g',
    price: 100,
    mrp: 120,
    stock: 24,
    image: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=400&q=80',
    description: 'Fresh organic yellow dal.',
    inStore: true,
    storeId: 'store_1'
  }
];

// Helper: decode a data URI or raw base64 image string into { mimeType, buffer }
function decodeImagePayload(imageStr) {
  if (!imageStr || typeof imageStr !== 'string') return null;
  const trimmed = imageStr.trim();
  const dataUriMatch = trimmed.match(/^data:([^;]+);base64,(.+)$/s);
  if (dataUriMatch) {
    return {
      mimeType: dataUriMatch[1],
      buffer: Buffer.from(dataUriMatch[2], 'base64')
    };
  }
  if (trimmed.length > 100 && !trimmed.startsWith('http') && !trimmed.startsWith('/')) {
    let mimeType = 'image/jpeg';
    if (trimmed.startsWith('iVBORw')) mimeType = 'image/png';
    else if (trimmed.startsWith('R0lGOD')) mimeType = 'image/gif';
    else if (trimmed.startsWith('UklGR')) mimeType = 'image/webp';
    return {
      mimeType,
      buffer: Buffer.from(trimmed, 'base64')
    };
  }
  return null;
}

const LIGHTWEIGHT_PRODUCT_PIPELINE = [
  { $sort: { createdAt: -1 } },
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
              '/api/products/',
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
import { resolveProductTaxMeta } from '../utils/invoiceGenerator.js';

// GET /api/products/:id/image
// Serve binary image for products stored as base64 data URIs (cached in RAM for <1ms hits)
router.get('/:id/image', async (req, res) => {
  try {
    const cacheKey = `prod:${req.params.id}`;
    const cached = getCachedImage(cacheKey);
    if (cached) return sendCachedImage(req, res, cached);

    if (!isMongoConnected) return res.status(404).end();
    const prod = await Product.findOne({ id: req.params.id }).select('image').lean();
    if (!prod || !prod.image) return res.status(404).end();

    if (prod.image.startsWith('http://') || prod.image.startsWith('https://')) {
      return res.redirect(302, prod.image);
    }

    const decoded = decodeImagePayload(prod.image);
    if (!decoded || !decoded.buffer.length) return res.status(404).end();

    const entry = setCachedImage(cacheKey, decoded.buffer, decoded.mimeType);
    if (entry) return sendCachedImage(req, res, entry);

    res.set('Content-Type', decoded.mimeType);
    res.set('Cache-Control', 'public, max-age=604800, immutable');
    return res.send(decoded.buffer);
  } catch (err) {
    return res.status(500).end();
  }
});

// GET /api/products
router.get('/', async (req, res) => {
  try {
    const { storeId, shopkeeperId } = req.query; // shopkeeperId legacy compat

    if (isMongoConnected) {
      let targetStoreId = storeId || shopkeeperId; // legacy compat

      if (targetStoreId) {
        // Resolve targetStoreId if it is a shopkeeper user ID (e.g. shop_1 or usr_...)
        let possibleStoreIds = [targetStoreId];
        if (targetStoreId.startsWith('shop_') || targetStoreId.startsWith('usr_')) {
          const staff = await StoreStaff.findOne({ userId: targetStoreId, status: 'ACTIVE' });
          if (staff && staff.storeId) {
            possibleStoreIds.push(staff.storeId);
            targetStoreId = staff.storeId;
          } else {
            const store = await Store.findOne({ managerId: targetStoreId });
            if (store && store.id) {
              possibleStoreIds.push(store.id);
              targetStoreId = store.id;
            }
          }
        } else if (targetStoreId.startsWith('store_')) {
          const staff = await StoreStaff.findOne({ storeId: targetStoreId, status: 'ACTIVE' });
          if (staff && staff.userId) {
            possibleStoreIds.push(staff.userId);
          }
        }

        const inventories = await StoreInventory.find({
          storeId: { $in: possibleStoreIds },
          isAvailable: { $ne: false }
        });

        // Also fetch approved price requests for this store to guarantee immediate price reflection
        const approvedPriceReqs = await PriceChangeRequest.find({
          storeId: { $in: possibleStoreIds },
          status: 'APPROVED'
        });

        const allProducts = await Product.aggregate(LIGHTWEIGHT_PRODUCT_PIPELINE);

        // Filter products visible to this store
        const visibleProducts = allProducts.filter(prod => {
          // If product was created specifically for a store, it must match targetStoreId
          if (prod.storeId && !possibleStoreIds.includes(prod.storeId)) return false;

          // Check visibleBranches
          const branches = prod.visibleBranches || [];
          if (branches.length === 0 || branches.includes('all') || possibleStoreIds.some(s => branches.includes(s))) {
            return true;
          }
          return false;
        });

        // Merge product data with store inventory data & approved price requests
        const merged = visibleProducts.map(prod => {
          const inv = inventories.find(i => i.productId === prod.id);

          // Priority 1: Approved Price Change Request for this branch
          const approvedReq = approvedPriceReqs.find(r => r.productId === prod.id);
          const approvedPrice = approvedReq ? Number(approvedReq.counterPrice || approvedReq.requestedPrice) : null;

          let price = prod.defaultPrice || prod.price || prod.mrp || 30;
          if (approvedPrice !== null && !isNaN(approvedPrice) && approvedPrice > 0) {
            price = approvedPrice;
          } else if (prod.defaultPrice !== undefined && prod.defaultPrice !== null && prod.defaultPrice > 0) {
            price = prod.defaultPrice;
          } else if (prod.price !== undefined && prod.price !== null && prod.price > 0) {
            price = prod.price;
          } else if (inv && inv.price !== undefined && inv.price !== null) {
            price = inv.price;
          } else if (inv && inv.sellingPrice !== undefined && inv.sellingPrice !== null) {
            price = inv.sellingPrice;
          }

          const mrp = (prod.mrp !== undefined && prod.mrp !== null && prod.mrp > 0)
            ? prod.mrp
            : (inv && inv.mrp ? inv.mrp : price);
          const stock = inv ? inv.stock : (prod.stock !== undefined && prod.stock !== null ? prod.stock : 0);
          
          // Self-heal: If an approved price exists without a StoreInventory entry, create it in the background
          if (approvedPrice !== null && !inv) {
            StoreInventory.create({
              id: 'inv_' + Date.now() + '_' + Math.floor(Math.random() * 1000),
              storeId: targetStoreId,
              productId: prod.id,
              price: approvedPrice,
              sellingPrice: approvedPrice,
              mrp: mrp || approvedPrice,
              stock: stock || 25,
              isAvailable: true
            }).catch(() => {});
          }

          let prodTranslations = prod.translations;
          if (!hasCompleteTranslations(prodTranslations)) {
            prodTranslations = translateTextInstant(prod.name);
            autoTranslateGroceryText(prod.name)
              .then(tr => Product.updateOne({ id: prod.id }, { $set: { translations: tr } }).catch(() => {}))
              .catch(() => {});
          }

          const taxMeta = resolveProductTaxMeta(prod);

          return {
            id: prod.id,
            name: prod.name,
            translations: prodTranslations,
            categoryId: prod.categoryId,
            categoryName: prod.categoryName,
            unit: prod.unit,
            price: Number(price),
            mrp: Number(mrp),
            stock: Number(stock),
            hsnCode: taxMeta.hsnCode,
            gstRate: taxMeta.gstRate,
            upc: taxMeta.upc,
            hasExplicitHsn: Boolean(prod.hsnCode && String(prod.hsnCode).trim()),
            isAnimation: Boolean(prod.isAnimation),
            visibleBranches: prod.visibleBranches || ['all'],
            storeId: targetStoreId,
            inStore: !!inv || !!approvedReq || (prod.visibleBranches && (prod.visibleBranches.includes('all') || possibleStoreIds.some(s => prod.visibleBranches.includes(s)))),
            rating: prod.rating || 4.8,
            deliveryTime: prod.deliveryTime || '8 mins',
            image: prod.image,
            description: prod.description || '',
            defaultPrice: prod.defaultPrice || prod.price || price
          };
        });

        return res.json(merged);
      }

      // Return master catalog augmented with inventory pricing
      const inventories = await StoreInventory.find({ isAvailable: true });
      const products = await Product.aggregate(LIGHTWEIGHT_PRODUCT_PIPELINE);

      if (products.length > 0) {
        const merged = products.map(prod => {
          const inv = inventories.find(i => i.productId === prod.id);
          const totalStock = inventories
            .filter(i => i.productId === prod.id)
            .reduce((sum, i) => sum + (i.stock || 0), 0);

          const prodObj = prod.toObject ? prod.toObject() : prod;
          let prodTranslations = prodObj.translations;
          if (!hasCompleteTranslations(prodTranslations)) {
            prodTranslations = translateTextInstant(prodObj.name);
            autoTranslateGroceryText(prodObj.name)
              .then(tr => Product.updateOne({ id: prodObj.id }, { $set: { translations: tr } }).catch(() => {}))
              .catch(() => {});
          }
          const defaultPrice = prodObj.defaultPrice || prodObj.price || (inv ? (inv.price || inv.sellingPrice) : (prodObj.mrp || 30));
          const mrp = prodObj.mrp || (inv ? inv.mrp : defaultPrice);
          const taxMeta = resolveProductTaxMeta(prodObj);

          return {
            ...prodObj,
            translations: prodTranslations,
            price: defaultPrice,
            defaultPrice,
            mrp,
            stock: totalStock,
            hsnCode: taxMeta.hsnCode,
            gstRate: taxMeta.gstRate,
            upc: taxMeta.upc,
            hasExplicitHsn: Boolean(prodObj.hsnCode && String(prodObj.hsnCode).trim()),
            isAnimation: Boolean(prodObj.isAnimation),
            visibleBranches: prodObj.visibleBranches || ['all'],
            inStore: true
          };
        });

        return res.json(merged);
      }
      return res.json([]);
    }

    res.json(memoryProducts);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/products
// Master catalog creation (Admin Only)
router.post('/', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const {
      name,
      categoryId,
      categoryName,
      unit,
      image,
      description,
      isAnimation,
      visibleBranches,
      defaultPrice,
      price,
      mrp,
      hsnCode,
      gstRate,
      upc,
      barcode
    } = req.body;

    if (!name) {
      return res.status(400).json({ error: 'Product name is required.' });
    }

    let assignedVisibleBranches = visibleBranches;
    if (!assignedVisibleBranches || assignedVisibleBranches.length === 0) {
      assignedVisibleBranches = ['all'];
    }

    const priceVal = Number(defaultPrice || price || 0);
    const mrpVal = Number(mrp || priceVal || 0);
    const generatedTranslations = await autoTranslateGroceryText(name);

    const newProd = {
      id: 'prod_' + Date.now(),
      name,
      translations: generatedTranslations,
      categoryId: categoryId || 'cat_1',
      categoryName: categoryName || 'General',
      unit: unit || '500 g',
      ratingAverage: 4.8,
      ratingCount: 0,
      image: image || 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=400&q=80',
      description: description || '',
      isAnimation: Boolean(isAnimation),
      visibleBranches: assignedVisibleBranches,
      storeId: null, // Master catalog product
      defaultPrice: priceVal,
      price: priceVal,
      mrp: mrpVal,
      hsnCode: hsnCode ? String(hsnCode).trim() : '',
      gstRate: (gstRate !== undefined && gstRate !== null && gstRate !== '') ? Number(gstRate) : null,
      upc: upc ? String(upc).trim() : (barcode ? String(barcode).trim() : ''),
      barcode: barcode ? String(barcode).trim() : (upc ? String(upc).trim() : '')
    };

    if (isMongoConnected) {
      const created = await Product.create(newProd);
      return res.status(201).json(created);
    }
    return res.status(500).json({ error: 'MongoDB required' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PUT /api/products/:id
// Update product in master catalog (Admin Only)
router.put('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    const {
      name,
      categoryId,
      categoryName,
      unit,
      image,
      description,
      isAnimation,
      visibleBranches,
      defaultPrice,
      price,
      mrp,
      hsnCode,
      gstRate,
      upc,
      barcode
    } = req.body;

    if (isMongoConnected) {
      const updateData = {};
      if (name !== undefined) {
        updateData.name = name;
        updateData.translations = await autoTranslateGroceryText(name);
      }
      if (categoryId !== undefined) updateData.categoryId = categoryId;
      if (categoryName !== undefined) updateData.categoryName = categoryName;
      if (unit !== undefined) updateData.unit = unit;
      if (image !== undefined && typeof image === 'string' && !image.startsWith('/api/products/')) {
        updateData.image = image;
        updateData.updatedAt = new Date();
      }
      if (description !== undefined) updateData.description = description;
      if (isAnimation !== undefined) updateData.isAnimation = Boolean(isAnimation);
      if (visibleBranches !== undefined) updateData.visibleBranches = visibleBranches;
      if (defaultPrice !== undefined) updateData.defaultPrice = Number(defaultPrice);
      if (price !== undefined) updateData.price = Number(price);
      if (mrp !== undefined) updateData.mrp = Number(mrp);
      if (hsnCode !== undefined) updateData.hsnCode = String(hsnCode || '').trim();
      if (gstRate !== undefined) {
        updateData.gstRate = (gstRate === '' || gstRate === null) ? null : Number(gstRate);
      }
      if (upc !== undefined) updateData.upc = String(upc || '').trim();
      if (barcode !== undefined) updateData.barcode = String(barcode || '').trim();

      const updated = await Product.findOneAndUpdate(
        { id: req.params.id },
        { $set: updateData },
        { new: true }
      );
      if (!updated) return res.status(404).json({ error: 'Product not found' });

      // Sync updated Master MRP & default price down to branch StoreInventory records
      const invSync = {};
      if (updateData.mrp !== undefined) invSync.mrp = updateData.mrp;
      if (updateData.defaultPrice !== undefined || updateData.price !== undefined) {
        const masterPrice = updateData.defaultPrice ?? updateData.price;
        invSync.price = masterPrice;
        invSync.sellingPrice = masterPrice;
      }
      if (Object.keys(invSync).length > 0) {
        try {
          await StoreInventory.updateMany({ productId: req.params.id }, { $set: invSync });
        } catch (_) {}
      }

      return res.json(updated);
    }
    return res.status(500).json({ error: 'MongoDB required' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/products/:id/tax (Shopkeeper or Admin quick update of HSN Code, GST Rate %, and UPC)
router.patch('/:id/tax', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    if (!isMongoConnected) return res.status(503).json({ error: 'Database unavailable' });
    const { hsnCode, gstRate, upc } = req.body;
    const updateData = {};
    if (hsnCode !== undefined) updateData.hsnCode = String(hsnCode || '').trim();
    if (gstRate !== undefined) {
      updateData.gstRate = (gstRate === '' || gstRate === null) ? null : Math.max(0, Number(gstRate));
    }
    if (upc !== undefined) {
      updateData.upc = String(upc || '').trim();
      updateData.barcode = String(upc || '').trim();
    }
    const updated = await Product.findOneAndUpdate(
      { id: req.params.id },
      { $set: updateData },
      { new: true }
    );
    if (!updated) return res.status(404).json({ error: 'Product not found' });
    const meta = resolveProductTaxMeta(updated);
    return res.json({
      ...updated.toObject(),
      hsnCode: meta.hsnCode,
      gstRate: meta.gstRate,
      upc: meta.upc
    });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// DELETE /api/products/:id
// Delete product from master catalog (Admin Only)
router.delete('/:id', authMiddleware, requireAdmin, async (req, res) => {
  try {
    if (isMongoConnected) {
      await Product.deleteOne({ id: req.params.id });
      await StoreInventory.deleteMany({ productId: req.params.id });
    }
    res.json({ message: 'Product deleted successfully' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/products/inventory
// Add a master product to a specific store's branch inventory (Shopkeeper)
router.post('/inventory', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { storeId, productId, price, mrp, stock } = req.body;
    let targetStoreId = req.user.storeId || storeId;

    if (isMongoConnected) {
      if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
        const staff = await StoreStaff.findOne({ userId: req.user.id, status: 'ACTIVE' });
        if (staff && staff.storeId) {
          targetStoreId = staff.storeId;
        }
      }

      if (!targetStoreId || !productId) {
        return res.status(400).json({ error: 'Store ID and Product ID are required.' });
      }

      const product = await Product.findOne({ id: productId });
      if (!product) {
        return res.status(404).json({ error: 'Master product not found' });
      }

      const initialStock = Number(stock !== undefined && stock !== null ? stock : 20);
      const sellingPrice = Number(price !== undefined && price !== null ? price : (product.defaultPrice || product.price || 0));
      const mrpVal = Number(mrp !== undefined && mrp !== null ? mrp : (product.mrp || sellingPrice));

      let inv = await StoreInventory.findOne({ storeId: targetStoreId, productId });
      if (inv) {
        inv.isAvailable = true;
        inv.stock = initialStock;
        if (price) inv.price = sellingPrice;
        if (mrpVal) inv.mrp = mrpVal;
        await inv.save();
      } else {
        inv = await StoreInventory.create({
          id: 'inv_' + Date.now() + Math.floor(Math.random() * 1000),
          storeId: targetStoreId,
          productId,
          price: sellingPrice,
          sellingPrice: sellingPrice,
          mrp: mrpVal,
          stock: initialStock,
          isAvailable: true
        });
      }

      // Record transaction
      try {
        const InventoryTransaction = (await import('../models/InventoryTransaction.js')).default;
        await InventoryTransaction.create({
          storeId: targetStoreId,
          productId,
          type: 'STOCK_IN',
          quantity: initialStock,
          previousStock: 0,
          newStock: initialStock,
          reason: 'Added from Master Catalog',
          createdBy: targetStoreId
        });
      } catch (_) {}

      return res.status(201).json(inv);
    }
    return res.status(500).json({ error: 'MongoDB required' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE /api/products/inventory/:productId
// Remove a product from a specific store's inventory (Shopkeeper)
router.delete('/inventory/:productId', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { productId } = req.params;
    let targetStoreId = req.user.storeId || req.query.storeId;

    if (isMongoConnected) {
      if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
        const staff = await StoreStaff.findOne({ userId: req.user.id, status: 'ACTIVE' });
        if (staff && staff.storeId) {
          targetStoreId = staff.storeId;
        }
      }

      if (!targetStoreId) {
        return res.status(400).json({ error: 'Store ID required' });
      }

      // Mark inventory unavailable for this store
      await StoreInventory.findOneAndUpdate(
        { storeId: targetStoreId, productId },
        { $set: { isAvailable: false, stock: 0 } }
      );

      return res.json({ message: 'Product removed from store inventory' });
    }
    return res.status(500).json({ error: 'MongoDB required' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PATCH /api/products/:id/stock
// Update stock in StoreInventory (auto-creates StoreInventory if missing for a valid master product)
router.patch('/:id/stock', authMiddleware, requireShopkeeper, async (req, res) => {
  try {
    const { stock, storeId } = req.body;
    const newStock = Math.max(0, Number(stock) || 0);
    let targetStoreId = storeId || req.user.storeId;

    if (isMongoConnected) {
      if (req.user.role === 'Shopkeeper' || req.user.role === 'Store Manager') {
        const staff = await StoreStaff.findOne({ userId: req.user.id, status: 'ACTIVE' });
        if (staff && staff.storeId) {
          targetStoreId = staff.storeId;
        } else if (!targetStoreId) {
          const store = await Store.findOne({ managerId: req.user.id });
          targetStoreId = store?.id || 'store_1';
        }
      } else if (!targetStoreId) {
        const defaultStore = await Store.findOne({ active: { $ne: false } }).sort({ createdAt: 1 });
        targetStoreId = defaultStore?.id || 'store_1';
      }

      if (!targetStoreId) return res.status(400).json({ error: 'storeId required' });

      let inv = await StoreInventory.findOne({ productId: req.params.id, storeId: targetStoreId });
      let prevStock = 0;

      if (!inv) {
        const product = await Product.findOne({ id: req.params.id });
        if (!product) return res.status(404).json({ error: 'Product not found' });

        const sellingPrice = Number(product.defaultPrice || product.price || product.mrp || 0);
        const mrpVal = Number(product.mrp || sellingPrice);

        inv = await StoreInventory.create({
          id: 'inv_' + Date.now() + '_' + Math.floor(Math.random() * 1000),
          storeId: targetStoreId,
          productId: product.id,
          price: sellingPrice,
          sellingPrice: sellingPrice,
          mrp: mrpVal,
          stock: newStock,
          isAvailable: true
        });
      } else {
        prevStock = inv.stock || 0;
        inv.stock = newStock;
        inv.isAvailable = true;
        await inv.save();
      }

      try {
        const InventoryTransaction = (await import('../models/InventoryTransaction.js')).default;
        await InventoryTransaction.create({
          storeId: targetStoreId,
          productId: req.params.id,
          type: newStock >= prevStock ? 'STOCK_IN' : 'STOCK_OUT',
          quantity: Math.abs(newStock - prevStock),
          previousStock: prevStock,
          newStock: newStock,
          reason: 'Manual adjustment',
          createdBy: req.user.id || targetStoreId
        });
      } catch (_) {}

      return res.json(inv);
    }
    return res.status(500).json({ error: 'MongoDB required' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/products/image-search (Smart Visual / Image Search with Hinglish synonyms + Similar Products)
router.post('/image-search', async (req, res) => {
  try {
    const { storeId, visualHint } = req.body;
    let targetStoreId = storeId || 'store_1';

    let allProds = [];
    if (isMongoConnected) {
      const inventories = await StoreInventory.find({ storeId: targetStoreId, isAvailable: { $ne: false } }).lean();
      const products = await Product.aggregate([
        { $sort: { createdAt: -1 } },
        ...LIGHTWEIGHT_PRODUCT_PIPELINE
      ]);
      allProds = products.map(prod => {
        const inv = inventories.find(i => i.productId === prod.id);
        return {
          id: prod.id,
          name: prod.name,
          categoryId: prod.categoryId,
          categoryName: prod.categoryName,
          unit: prod.unit,
          price: Number(inv ? (inv.price || inv.sellingPrice) : (prod.defaultPrice || prod.price || 30)),
          mrp: Number(inv ? (inv.mrp || prod.mrp) : (prod.mrp || 35)),
          stock: Number(inv ? inv.stock : (prod.stock || 0)),
          image: prod.image,
          inStore: !!inv,
          isAnimation: Boolean(prod.isAnimation)
        };
      });
    } else {
      allProds = memoryProducts;
    }

    const rawHint = String(visualHint || '').trim();
    const cleanedName = rawHint
      .replace(/\.[a-zA-Z0-9]{2,5}$/g, '')
      .replace(/^(img|pxl|cap|dcim|photo|image|screenshot|scaled_image_picker)[_\-\d\s]*/i, '')
      .replace(/[_\-]+/g, ' ')
      .trim();

    const SYNONYM_GROUPS = [
      ['milk', 'dudh', 'doodh', 'dairy', 'amul', 'paneer', 'dahi', 'curd'],
      ['maggi', 'maggie', 'noodle', 'noodles', 'pasta', 'yippee', 'instant', 'macaroni', 'snacks', 'munchies'],
      ['atta', 'aata', 'flour', 'wheat', 'chakki', 'maida', 'besan', 'rice', 'chawal', 'dal', 'daal'],
      ['oil', 'tel', 'tail', 'mustard', 'sarson', 'refined', 'ghee', 'fortune'],
      ['sugar', 'cheeni', 'chini', 'suger', 'shakar', 'salt', 'namak', 'tata'],
      ['tea', 'chai', 'chay', 'coffee'],
      ['chips', 'namkeen', 'bhujia', 'bhujiya', 'bikaji', 'sev', 'snacks', 'munchies', 'kurkure', 'lays', 'kuch'],
      ['biscuit', 'biskut', 'rusk', 'parle', 'bread', 'bakery', 'cookies', 'cake'],
      ['coke', 'coca', 'cola', 'pepsi', 'sprite', 'drink', 'cold', 'juice', 'soda', 'beverage'],
      ['vegetable', 'sabzi', 'sabji', 'tomato', 'tamatar', 'potato', 'aloo', 'onion', 'pyaz', 'fruit', 'apple', 'seb', 'banana', 'kela']
    ];

    const queryTokens = cleanedName.toLowerCase().split(/\s+/).filter(t => t.length >= 2);
    const expandedTokens = new Set(queryTokens);
    for (const tok of queryTokens) {
      for (const group of SYNONYM_GROUPS) {
        if (group.some(g => g === tok || g.includes(tok) || tok.includes(g))) {
          group.forEach(g => expandedTokens.add(g));
        }
      }
    }

    const exactMatches = [];
    const similarProducts = [];

    if (queryTokens.length > 0) {
      for (const prod of allProds) {
        const nameLower = (prod.name || '').toLowerCase();
        const catLower = (prod.categoryName || '').toLowerCase();
        const isDirect = queryTokens.some(t => nameLower.includes(t));
        const isRelated = Array.from(expandedTokens).some(t => nameLower.includes(t) || catLower.includes(t));
        if (isDirect) {
          exactMatches.push(prod);
        } else if (isRelated) {
          similarProducts.push(prod);
        }
      }
      if (exactMatches.length > 0) {
        const matchedCats = new Set(exactMatches.map(p => (p.categoryId || p.categoryName || '').toLowerCase()));
        const exactIds = new Set(exactMatches.map(p => p.id));
        const simIds = new Set(similarProducts.map(p => p.id));
        for (const prod of allProds) {
          if (exactIds.has(prod.id) || simIds.has(prod.id)) continue;
          const catKey = (prod.categoryId || prod.categoryName || '').toLowerCase();
          if (matchedCats.has(catKey)) similarProducts.push(prod);
        }
      }
      if (similarProducts.length === 0 && exactMatches.length === 0) {
        similarProducts.push(...allProds.slice(0, 6));
      }
    } else {
      similarProducts.push(...allProds.slice(0, 8));
    }

    return res.json({
      success: true,
      detectedName: cleanedName,
      isAvailable: exactMatches.length > 0,
      totalMatches: exactMatches.length,
      products: exactMatches,
      similarProducts: similarProducts.slice(0, 8)
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

export default router;
