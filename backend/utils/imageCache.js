import crypto from 'crypto';

/**
 * Lightweight in-memory LRU cache for binary images served from MongoDB base64 docs.
 * Avoids repeated MongoDB queries and multi-MB base64 decoding on every dashboard load.
 */
const MAX_ENTRIES = 160;
const MAX_TOTAL_BYTES = 80 * 1024 * 1024; // 80 MB

const cache = new Map(); // key -> { buffer, mimeType, etag, size }
let totalBytes = 0;

export function getCachedImage(key) {
  const entry = cache.get(key);
  if (!entry) return null;
  // Refresh LRU order
  cache.delete(key);
  cache.set(key, entry);
  return entry;
}

export function setCachedImage(key, buffer, mimeType) {
  if (!buffer || !buffer.length || buffer.length > 15 * 1024 * 1024) return null;

  if (cache.has(key)) {
    totalBytes -= cache.get(key).size;
    cache.delete(key);
  }

  while ((cache.size >= MAX_ENTRIES || totalBytes + buffer.length > MAX_TOTAL_BYTES) && cache.size > 0) {
    const oldestKey = cache.keys().next().value;
    const oldest = cache.get(oldestKey);
    totalBytes -= oldest.size;
    cache.delete(oldestKey);
  }

  const etag = `"${crypto.createHash('md5').update(buffer).digest('hex')}"`;
  const entry = { buffer, mimeType, etag, size: buffer.length };
  cache.set(key, entry);
  totalBytes += entry.size;
  return entry;
}

export function invalidateCachedImage(key) {
  const entry = cache.get(key);
  if (entry) {
    totalBytes -= entry.size;
    cache.delete(key);
  }
}

export function sendCachedImage(req, res, entry) {
  res.set('Content-Type', entry.mimeType);
  res.set('ETag', entry.etag);
  res.set('Cache-Control', 'public, max-age=604800, immutable');
  if (req.headers['if-none-match'] === entry.etag) {
    return res.status(304).end();
  }
  return res.send(entry.buffer);
}
