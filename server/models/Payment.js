const mongoose = require('mongoose');

const paymentSchema = new mongoose.Schema(
  {
    tx_ref: {
      type: String,
      required: true,
      unique: true,
      trim: true
    },
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true
    },
    amount: {
      type: Number,
      required: true,
      min: 0
    },
    currency: {
      type: String,
      default: 'ETB',
      uppercase: true,
      trim: true
    },
    status: {
      type: String,
      enum: ['pending', 'success', 'failed'],
      default: 'pending',
      index: true
    },
    purpose: {
      type: String,
      default: 'wallet_topup',
      trim: true
    },
    checkoutUrl: {
      type: String,
      default: ''
    },
    chapaReference: {
      type: String,
      default: ''
    },
    failureReason: {
      type: String,
      default: ''
    },
    verifiedAt: {
      type: Date,
      default: null
    },
    creditedAt: {
      type: Date,
      default: null
    }
  },
  { timestamps: true }
);

paymentSchema.index({ userId: 1, createdAt: -1 });

module.exports = mongoose.model('Payment', paymentSchema);
