const crypto = require('crypto');

const Payment = require('../models/Payment');
const Wallet = require('../models/Wallet');
const {
  initializeTransaction,
  verifyTransaction
} = require('../services/chapa');
const { settlePayment } = require('../services/paymentSettlement');

const MIN_TOP_UP = 10;
const MAX_TOP_UP = 5000;
const CURRENCY = 'ETB';

const publicBaseUrl = () =>
  (process.env.APP_BASE_URL || 'https://dida-api.onrender.com').replace(/\/+$/, '');

const roundMoney = (value) => Math.round(value * 100) / 100;

const generateTxRef = () =>
  `DIDA-TOPUP-${Date.now()}-${crypto.randomBytes(4).toString('hex')}`;

const splitName = (fullName) => {
  const parts = String(fullName || '').trim().split(/\s+/).filter(Boolean);
  const firstName = parts.shift() || 'DiDa';
  const lastName = parts.join(' ') || 'Passenger';
  return { firstName, lastName };
};

const safeEqual = (left, right) => {
  const a = Buffer.from(String(left));
  const b = Buffer.from(String(right));
  return a.length === b.length && crypto.timingSafeEqual(a, b);
};

const isValidSignature = (rawBody, signature) => {
  const secret = process.env.CHAPA_WEBHOOK_SECRET;
  if (!secret || !rawBody || !signature) return false;

  const digest = crypto.createHmac('sha256', secret).update(rawBody).digest();
  const expectedHex = digest.toString('hex');
  const expectedBase64 = digest.toString('base64');
  const provided = String(signature).trim();

  return (
    safeEqual(provided.toLowerCase(), expectedHex.toLowerCase()) ||
    safeEqual(provided, expectedBase64)
  );
};

const failPayment = async (payment, reason) => {
  if (!payment) return;
  try {
    await Payment.findOneAndUpdate(
      { _id: payment._id, status: 'pending' },
      {
        $set: {
          status: 'failed',
          failureReason: String(reason || '').slice(0, 500),
          verifiedAt: new Date()
        }
      }
    );
  } catch (error) {
    console.error('Could not mark payment failed:', error.message);
  }
};

// POST /payments/initialize
exports.initialize = async (req, res) => {
  const amount = Number(req.body.amount);

  if (
    !Number.isFinite(amount) ||
    amount < MIN_TOP_UP ||
    amount > MAX_TOP_UP
  ) {
    return res.status(400).json({
      success: false,
      message: `Enter an amount between ${MIN_TOP_UP} and ${MAX_TOP_UP} ETB`
    });
  }

  if (Math.abs(roundMoney(amount) - amount) > 0.000001) {
    return res.status(400).json({
      success: false,
      message: 'Amount can have at most two decimal places'
    });
  }

  const roundedAmount = roundMoney(amount);
  const txRef = generateTxRef();
  let payment;

  try {
    payment = await Payment.create({
      tx_ref: txRef,
      userId: req.user._id,
      amount: roundedAmount,
      currency: CURRENCY,
      status: 'pending',
      purpose: 'wallet_topup'
    });

    const { firstName, lastName } = splitName(req.user.fullName);
    const baseUrl = publicBaseUrl();
    const returnUrl = `${baseUrl}/payment-done`;
    const callbackUrl = `${baseUrl}/chapa/webhook`;

    const { checkoutUrl } = await initializeTransaction({
      amount: roundedAmount,
      currency: CURRENCY,
      email: req.user.email,
      firstName,
      lastName,
      txRef,
      returnUrl,
      callbackUrl,
      title: 'DiDa Wallet',
      description: 'Add money to your DiDa wallet'
    });

    payment.checkoutUrl = checkoutUrl;
    await payment.save();

    return res.status(201).json({
      success: true,
      data: {
        tx_ref: txRef,
        checkout_url: checkoutUrl,
        return_url: returnUrl,
        amount: roundedAmount,
        currency: CURRENCY
      }
    });
  } catch (error) {
    await failPayment(payment, error.message);

    if (error.code === 'CHAPA_NOT_CONFIGURED') {
      return res.status(503).json({
        success: false,
        message: 'Chapa is not configured on the server'
      });
    }

    console.error(
      'Could not initialize Chapa payment:',
      error.code || 'CHAPA_ERROR',
      error.statusCode || '',
      error.message,
      error.details ? JSON.stringify(error.details) : ''
    );
    return res.status(502).json({
      success: false,
      message: 'Could not start the Chapa payment. Please try again.'
    });
  }
};

// GET /payments/:tx_ref/status
exports.status = async (req, res) => {
  try {
    const txRef = String(req.params.tx_ref || '').trim();
    let payment = await Payment.findOne({
      tx_ref: txRef,
      userId: req.user._id
    });

    if (!payment) {
      return res.status(404).json({
        success: false,
        message: 'Payment not found'
      });
    }

    if (payment.status === 'pending') {
      try {
        const chapaData = await verifyTransaction(payment.tx_ref);
        payment = await settlePayment(payment, chapaData);
      } catch (error) {
        // A verify failure must not turn a possibly successful payment into a
        // failure. Leave it pending so the next poll or webhook can settle it.
        console.error(
          `Could not verify Chapa payment ${payment.tx_ref}:`,
          error.message
        );
      }
    }

    const wallet = await Wallet.findOne({ passengerId: req.user._id });

    return res.json({
      success: true,
      data: {
        tx_ref: payment.tx_ref,
        status: payment.status,
        amount: payment.amount,
        currency: payment.currency,
        balance: wallet ? wallet.balance : 0,
        failure_reason: payment.failureReason || ''
      }
    });
  } catch (error) {
    console.error('Could not read payment status:', error.message);
    return res.status(500).json({
      success: false,
      message: 'Could not read the payment status'
    });
  }
};

// POST /chapa/webhook
exports.webhook = async (req, res) => {
  const signature =
    req.header('x-chapa-signature') || req.header('chapa-signature');

  if (!isValidSignature(req.rawBody, signature)) {
    return res.status(401).json({
      success: false,
      message: 'Invalid Chapa webhook signature'
    });
  }

  let body;
  try {
    body = JSON.parse(req.rawBody.toString('utf8'));
  } catch (_) {
    return res.status(400).json({
      success: false,
      message: 'Invalid webhook payload'
    });
  }

  const txRef =
    body.tx_ref ||
    body.trx_ref ||
    (body.data && (body.data.tx_ref || body.data.trx_ref));

  if (!txRef) {
    return res.status(200).json({ success: true });
  }

  try {
    const payment = await Payment.findOne({ tx_ref: String(txRef) });
    if (!payment || payment.status !== 'pending') {
      return res.status(200).json({ success: true });
    }

    const chapaData = await verifyTransaction(payment.tx_ref);
    await settlePayment(payment, chapaData);
  } catch (error) {
    // Respond 200 quickly so Chapa does not retry endlessly. The polling
    // endpoint retries verification while the payment is still pending.
    console.error(`Chapa webhook could not settle ${txRef}:`, error.message);
  }

  return res.status(200).json({ success: true });
};

// GET /payment-done
exports.paymentDone = (req, res) => {
  res.type('html').send(`<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Payment received - DiDa</title>
  </head>
  <body style="margin:0;background:#0a0e17;color:#ffffff;font-family:Arial,Helvetica,sans-serif;display:flex;min-height:100vh;align-items:center;justify-content:center;">
    <div style="max-width:360px;padding:32px;text-align:center;">
      <div style="width:56px;height:56px;line-height:56px;border-radius:18px;background:#c8f31d;color:#0a0e17;font-size:26px;font-weight:800;margin:0 auto 20px;">D</div>
      <h1 style="font-size:22px;margin:0 0 10px;">Payment received</h1>
      <p style="color:#8a93a3;font-size:14px;line-height:22px;margin:0;">Return to the DiDa app. Your wallet balance will update once Chapa confirms the payment.</p>
    </div>
  </body>
</html>`);
};
