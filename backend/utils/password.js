import crypto from 'crypto';

const KEY_LEN = 64;

export function isHashed(password) {
  return typeof password === 'string' && password.startsWith('scrypt$');
}

export function hashPassword(plain) {
  if (!plain || typeof plain !== 'string') return '';
  if (isHashed(plain)) return plain;
  const salt = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(plain, salt, KEY_LEN).toString('hex');
  return `scrypt$${salt}$${derived}`;
}

export function verifyPassword(plain, stored) {
  if (!plain || !stored || typeof plain !== 'string' || typeof stored !== 'string') {
    return false;
  }
  if (!isHashed(stored)) {
    // Legacy plaintext match (caller should immediately upgrade to scrypt hash)
    return plain === stored;
  }
  const parts = stored.split('$');
  if (parts.length !== 3) return false;
  const [, salt, hashHex] = parts;
  const derived = crypto.scryptSync(plain, salt, KEY_LEN);
  const storedBuf = Buffer.from(hashHex, 'hex');
  if (derived.length !== storedBuf.length) return false;
  return crypto.timingSafeEqual(derived, storedBuf);
}
