const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');

const User = require('../models/User');
const Wallet = require('../models/Wallet');
const OtpCode = require('../models/OtpCode');
const { sendOtpEmail } = require('../services/mailer');
const {
  OTP_TTL_MS,
  OTP_RESEND_COOLDOWN_MS,
  OTP_MAX_ATTEMPTS,
  generateOtpCode,
  hashOtpCode,
  codesMatch
} = require('../services/otp');

const JWT_SECRET = process.env.JWT_SECRET;
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const normalizeEmail = (value) => String(value || '').trim().toLowerCase();

const normalizeName = (value) => String(value || '').trim();

const authResponse = (user) => ({
  token: jwt.sign({ userId: user._id, role: user.role }, JWT_SECRET, {
    expiresIn: '24h'
  }),
  user: {
    id: user._id,
    fullName: user.fullName,
    email: user.email,
    phone: user.phone || '',
    role: user.role,
    hasPassword: Boolean(user.passwordHash)
  }
});

const sendError = (res, error) => {
  if (error.code === 'EMAIL_NOT_CONFIGURED') {
    return res.status(503).json({ success: false, message: error.message });
  }

  if (error.statusCode) {
    return res.status(error.statusCode).json({
      success: false,
      message: error.message,
      data: error.data || null
    });
  }

  // Nodemailer and email API errors (bad credentials, unreachable host, etc.).
  if (
    error.code === 'EMAIL_SEND_FAILED' ||
    error.code === 'EAUTH' ||
    error.code === 'EENVELOPE' ||
    error.code === 'ECONNECTION' ||
    error.responseCode ||
    error.command
  ) {
    console.error('OTP email send failed:', error.message);
    return res.status(502).json({
      success: false,
      message: 'Could not send the verification email. Please try again.'
    });
  }

  console.error('OTP error:', error);
  return res.status(500).json({
    success: false,
    message: 'Something went wrong. Please try again.'
  });
};

/**
 * Creates (or replaces) the active code for an email + purpose and sends it.
 * Sending happens first so a failed email never leaves a stale code behind.
 */
const issueOtp = async ({ email, purpose, payload }) => {
  const existing = await OtpCode.findOne({ email, purpose });
  if (existing && existing.lastSentAt) {
    const elapsed = Date.now() - existing.lastSentAt.getTime();
    if (elapsed < OTP_RESEND_COOLDOWN_MS) {
      const retryAfter = Math.ceil((OTP_RESEND_COOLDOWN_MS - elapsed) / 1000);
      const error = new Error(
        `Please wait ${retryAfter} second${retryAfter === 1 ? '' : 's'} before requesting another code.`
      );
      error.statusCode = 429;
      error.data = { retryAfterSeconds: retryAfter };
      throw error;
    }
  }

  const code = generateOtpCode();
  await sendOtpEmail({
    to: email,
    code,
    purpose,
    fullName: payload && payload.fullName
  });

  await OtpCode.findOneAndUpdate(
    { email, purpose },
    {
      $set: {
        codeHash: hashOtpCode(email, purpose, code),
        attempts: 0,
        payload: payload || null,
        lastSentAt: new Date(),
        expiresAt: new Date(Date.now() + OTP_TTL_MS)
      }
    },
    { upsert: true, new: true, runValidators: true }
  );
};

/**
 * Validates a submitted code. Returns `{ record }` on success, or
 * `{ status, message }` on failure. Successful records are left in place so
 * the caller can decide when to consume them.
 */
const checkOtp = async ({ email, purpose, code }) => {
  if (!/^\d{6}$/.test(code)) {
    return { status: 400, message: 'Enter the 6-digit verification code.' };
  }

  const record = await OtpCode.findOne({ email, purpose });
  if (!record) {
    return {
      status: 400,
      message: 'Verification code has expired. Request a new one.'
    };
  }

  if (record.expiresAt.getTime() <= Date.now()) {
    await record.deleteOne();
    return {
      status: 400,
      message: 'Verification code has expired. Request a new one.'
    };
  }

  if (record.attempts >= OTP_MAX_ATTEMPTS) {
    await record.deleteOne();
    return {
      status: 429,
      message: 'Too many incorrect attempts. Request a new code.'
    };
  }

  if (!codesMatch(record.codeHash, hashOtpCode(email, purpose, code))) {
    record.attempts += 1;
    await record.save();
    const remaining = OTP_MAX_ATTEMPTS - record.attempts;
    return {
      status: 400,
      message:
        remaining > 0
          ? `Incorrect verification code. ${remaining} attempt${remaining === 1 ? '' : 's'} left.`
          : 'Too many incorrect attempts. Request a new code.'
    };
  }

  return { record };
};

const requestRegistrationOtp = async (req, res) => {
  try {
    const fullName = normalizeName(req.body.fullName);
    const email = normalizeEmail(req.body.email);
    const password = String(req.body.password || '');
    const phone = normalizeName(req.body.phone);

    if (!fullName || !email || !EMAIL_PATTERN.test(email)) {
      return res.status(400).json({
        success: false,
        message: 'Full name and a valid email address are required'
      });
    }

    if (password.length < 6) {
      return res.status(400).json({
        success: false,
        message: 'Password must be at least 6 characters'
      });
    }

    if (await User.findOne({ email })) {
      return res.status(409).json({
        success: false,
        message: 'Email already registered'
      });
    }

    const passwordHash = await bcrypt.hash(password, 10);

    await issueOtp({
      email,
      purpose: 'register',
      payload: { fullName, phone, passwordHash }
    });

    res.json({
      success: true,
      message: 'Verification code sent',
      data: { email, expiresInSeconds: Math.round(OTP_TTL_MS / 1000) }
    });
  } catch (error) {
    sendError(res, error);
  }
};

const resendRegistrationOtp = async (req, res) => {
  try {
    const email = normalizeEmail(req.body.email);
    if (!EMAIL_PATTERN.test(email)) {
      return res.status(400).json({
        success: false,
        message: 'Enter a valid email address'
      });
    }

    const pending = await OtpCode.findOne({ email, purpose: 'register' });
    if (!pending || !pending.payload) {
      return res.status(400).json({
        success: false,
        message: 'Start registration again to request a new code.'
      });
    }

    await issueOtp({
      email,
      purpose: 'register',
      payload: pending.payload
    });

    res.json({
      success: true,
      message: 'Verification code sent',
      data: { email, expiresInSeconds: Math.round(OTP_TTL_MS / 1000) }
    });
  } catch (error) {
    sendError(res, error);
  }
};

const verifyRegistrationOtp = async (req, res) => {
  try {
    const email = normalizeEmail(req.body.email);
    const code = String(req.body.code || '').trim();

    if (!EMAIL_PATTERN.test(email)) {
      return res.status(400).json({
        success: false,
        message: 'Enter a valid email address'
      });
    }

    const result = await checkOtp({ email, purpose: 'register', code });
    if (!result.record) {
      return res.status(result.status).json({
        success: false,
        message: result.message
      });
    }

    const { payload } = result.record;
    if (!payload || !payload.fullName || !payload.passwordHash) {
      await result.record.deleteOne();
      return res.status(400).json({
        success: false,
        message: 'Registration details are missing. Start registration again.'
      });
    }

    if (await User.findOne({ email })) {
      await result.record.deleteOne();
      return res.status(409).json({
        success: false,
        message: 'Email already registered'
      });
    }

    let user;
    try {
      user = await User.create({
        fullName: payload.fullName,
        email,
        phone: payload.phone || undefined,
        passwordHash: payload.passwordHash,
        role: 'passenger'
      });
    } catch (error) {
      if (error.code === 11000) {
        return res.status(409).json({
          success: false,
          message: 'Email already registered'
        });
      }
      throw error;
    }

    try {
      await Wallet.create({ passengerId: user._id, balance: 0 });
    } catch (error) {
      // Do not leave a half-created account behind if the wallet fails.
      await User.deleteOne({ _id: user._id });
      throw error;
    }
    await result.record.deleteOne();

    res.status(201).json({
      success: true,
      message: 'Account verified',
      data: authResponse(user)
    });
  } catch (error) {
    sendError(res, error);
  }
};

const requestPasswordReset = async (req, res) => {
  try {
    const email = normalizeEmail(req.body.email);
    if (!EMAIL_PATTERN.test(email)) {
      return res.status(400).json({
        success: false,
        message: 'Enter a valid email address'
      });
    }

    const user = await User.findOne({ email, role: 'passenger' });
    if (user) {
      await issueOtp({
        email,
        purpose: 'reset',
        payload: { userId: String(user._id) }
      });
    }

    // Always report success so the endpoint cannot be used to discover which
    // email addresses have a DiDa account.
    res.json({
      success: true,
      message:
        'If that email is registered, a verification code has been sent.',
      data: { email, expiresInSeconds: Math.round(OTP_TTL_MS / 1000) }
    });
  } catch (error) {
    sendError(res, error);
  }
};

const resendPasswordResetOtp = async (req, res) => {
  try {
    const email = normalizeEmail(req.body.email);
    if (!EMAIL_PATTERN.test(email)) {
      return res.status(400).json({
        success: false,
        message: 'Enter a valid email address'
      });
    }

    const user = await User.findOne({ email, role: 'passenger' });
    if (user) {
      await issueOtp({
        email,
        purpose: 'reset',
        payload: { userId: String(user._id) }
      });
    }

    res.json({
      success: true,
      message:
        'If that email is registered, a verification code has been sent.',
      data: { email, expiresInSeconds: Math.round(OTP_TTL_MS / 1000) }
    });
  } catch (error) {
    sendError(res, error);
  }
};

const verifyPasswordResetOtp = async (req, res) => {
  try {
    const email = normalizeEmail(req.body.email);
    const code = String(req.body.code || '').trim();

    if (!EMAIL_PATTERN.test(email)) {
      return res.status(400).json({
        success: false,
        message: 'Enter a valid email address'
      });
    }

    const result = await checkOtp({ email, purpose: 'reset', code });
    if (!result.record) {
      return res.status(result.status).json({
        success: false,
        message: result.message
      });
    }

    await result.record.deleteOne();

    const resetToken = jwt.sign(
      { email, purpose: 'password-reset' },
      JWT_SECRET,
      { expiresIn: '15m' }
    );

    res.json({
      success: true,
      message: 'Code verified',
      data: { email, resetToken }
    });
  } catch (error) {
    sendError(res, error);
  }
};

const resetPassword = async (req, res) => {
  try {
    const resetToken = String(req.body.resetToken || '').trim();
    const password = String(req.body.password || '');

    if (password.length < 6) {
      return res.status(400).json({
        success: false,
        message: 'Password must be at least 6 characters'
      });
    }

    if (!resetToken) {
      return res.status(401).json({
        success: false,
        message: 'Reset code expired. Request a new one.'
      });
    }

    let payload;
    try {
      payload = jwt.verify(resetToken, JWT_SECRET);
    } catch (_) {
      return res.status(401).json({
        success: false,
        message: 'Reset code expired. Request a new one.'
      });
    }

    if (!payload || payload.purpose !== 'password-reset') {
      return res.status(401).json({
        success: false,
        message: 'Reset code expired. Request a new one.'
      });
    }

    const email = normalizeEmail(payload.email);
    const user = await User.findOne({ email, role: 'passenger' });
    if (!user) {
      return res.status(404).json({
        success: false,
        message: 'Account not found'
      });
    }

    user.passwordHash = await bcrypt.hash(password, 10);
    await user.save();

    res.json({
      success: true,
      message: 'Password updated. You can sign in now.'
    });
  } catch (error) {
    sendError(res, error);
  }
};

module.exports = {
  requestRegistrationOtp,
  resendRegistrationOtp,
  verifyRegistrationOtp,
  requestPasswordReset,
  resendPasswordResetOtp,
  verifyPasswordResetOtp,
  resetPassword
};
