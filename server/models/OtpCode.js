const mongoose = require('mongoose');

const otpCodeSchema = new mongoose.Schema(
  {
    email: {
      type: String,
      required: true,
      lowercase: true,
      trim: true
    },
    purpose: {
      type: String,
      enum: ['register', 'reset'],
      required: true
    },
    codeHash: {
      type: String,
      required: true
    },
    attempts: {
      type: Number,
      default: 0
    },
    // Registration details held until the email address is verified.
    payload: {
      type: mongoose.Schema.Types.Mixed,
      default: null
    },
    lastSentAt: {
      type: Date,
      default: Date.now
    },
    expiresAt: {
      type: Date,
      required: true
    }
  },
  { timestamps: true }
);

// One active code per email address and purpose. A new code replaces the old.
otpCodeSchema.index({ email: 1, purpose: 1 }, { unique: true });

// Let MongoDB remove expired codes automatically.
otpCodeSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 0 });

module.exports = mongoose.model('OtpCode', otpCodeSchema);
