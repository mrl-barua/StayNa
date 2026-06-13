import { randomInt } from 'crypto';

// Unambiguous alphabet (no 0/O/1/l/I) so a copied/typed temp password is hard
// to misread. Mixed case + digits + a few symbols for strength.
const ALPHABET =
  'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789@#%&*';

/** Cryptographically-random temporary password (default 16 chars). */
export function generateTempPassword(length = 16): string {
  let out = '';
  for (let i = 0; i < length; i++) {
    out += ALPHABET[randomInt(ALPHABET.length)];
  }
  return out;
}
