const crypto = require('crypto');

const OTP_TTL_MS = 10 * 60 * 1000;
const OTP_RESEND_COOLDOWN_MS = 60 * 1000;
const OTP_MAX_ATTEMPTS = 5;

const generateOtpCode = () =>
  String(crypto.randomInt(0, 1000000)).padStart(6, '0');

const hashOtpCode = (email, purpose, code) =>
  crypto
    .createHmac('sha256', process.env.JWT_SECRET || 'dida-otp-secret')
    .update(`${purpose}:${String(email).toLowerCase()}:${code}`)
    .digest('hex');

const codesMatch = (expected, received) => {
  const a = Buffer.from(String(expected || ''), 'hex');
  const b = Buffer.from(String(received || ''), 'hex');
  return a.length === b.length && a.length > 0 && crypto.timingSafeEqual(a, b);
};

module.exports = {
  OTP_TTL_MS,
  OTP_RESEND_COOLDOWN_MS,
  OTP_MAX_ATTEMPTS,
  generateOtpCode,
  hashOtpCode,
  codesMatch
};
