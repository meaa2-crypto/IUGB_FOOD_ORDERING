const crypto = require('crypto');

function generateID(prefix = '', length = 10) {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  let result = '';
  const needed = length - prefix.length;
  for (let i = 0; i < needed; i++) {
    result += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return prefix + result;
}

function sha256Hex(input) {
  return crypto.createHash('sha256').update(input).digest('hex');
}

function generateToken() {
  return crypto.randomBytes(48).toString('hex');
}

module.exports = {
  generateID,
  sha256Hex,
  generateToken,
};
