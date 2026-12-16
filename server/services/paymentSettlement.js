const mongoose = require('mongoose');

const Payment = require('../models/Payment');
const Wallet = require('../models/Wallet');
const Transaction = require('../models/Transaction');

const toCents = (value) => Math.round(Number(value) * 100);

const normalizeStatus = (value) => String(value || '').trim().toLowerCase();

const validateChapaData = (payment, chapaData) => {
  const txRef = String(chapaData.tx_ref || chapaData.trx_ref || '');
  if (txRef !== payment.tx_ref) {
    return 'Chapa returned a different transaction reference';
  }

  if (
    String(chapaData.currency || '').toUpperCase() !==
    String(payment.currency || 'ETB').toUpperCase()
  ) {
    return 'Chapa returned a different currency';
  }

  if (toCents(chapaData.amount) !== toCents(payment.amount)) {
    return 'Chapa returned a different amount';
  }

  return null;
};

const markFailed = async (paymentId, reason) => {
  const payment = await Payment.findOneAndUpdate(
    { _id: paymentId, status: 'pending' },
    {
      $set: {
        status: 'failed',
        failureReason: reason,
        verifiedAt: new Date()
      }
    },
    { new: true }
  );

  return payment || Payment.findById(paymentId);
};

/**
 * Credits the wallet exactly once. The Payment status transition and wallet
 * credit happen in one MongoDB transaction so a webhook and a polling request
 * cannot both credit the same top-up.
 */
const creditPayment = async (payment, chapaData = {}) => {
  const session = await mongoose.startSession();
  let settled = null;

  try {
    await session.withTransaction(async () => {
      const current = await Payment.findById(payment._id).session(session);
      if (!current) {
        throw new Error('Payment not found');
      }

      if (current.status !== 'pending') {
        settled = current;
        return;
      }

      current.status = 'success';
      current.chapaReference = String(
        chapaData.reference || current.chapaReference || ''
      );
      current.verifiedAt = new Date();
      current.creditedAt = new Date();
      current.failureReason = '';
      await current.save({ session });

      const wallet = await Wallet.findOneAndUpdate(
        { passengerId: current.userId },
        {
          $inc: { balance: current.amount },
          $set: { lastUpdated: new Date() }
        },
        {
          new: true,
          upsert: true,
          setDefaultsOnInsert: true,
          session
        }
      );

      await Transaction.create(
        [
          {
            walletId: wallet._id,
            passengerId: current.userId,
            paymentId: current._id,
            type: 'credit',
            amount: current.amount,
            description: `Wallet top-up via Chapa - ${current.tx_ref}`
          }
        ],
        { session }
      );

      settled = current;
    });
  } finally {
    await session.endSession();
  }

  return settled || Payment.findById(payment._id);
};

/**
 * Applies the result of a Chapa verify call to a Payment.
 * Safe to call from both the webhook and the status polling endpoint.
 */
const settlePayment = async (payment, chapaData) => {
  const status = normalizeStatus(chapaData && chapaData.status);

  if (status === 'success') {
    const mismatch = validateChapaData(payment, chapaData);
    if (mismatch) {
      console.error(`Chapa payment ${payment.tx_ref} rejected: ${mismatch}`);
      return markFailed(payment._id, mismatch);
    }
    return creditPayment(payment, chapaData);
  }

  if (status === 'failed' || status === 'cancelled' || status === 'canceled') {
    return markFailed(payment._id, `Chapa reported ${status}`);
  }

  return Payment.findById(payment._id);
};

module.exports = {
  settlePayment,
  creditPayment,
  markFailed,
  validateChapaData
};
