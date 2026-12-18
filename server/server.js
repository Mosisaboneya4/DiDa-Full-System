const express = require('express');
const path = require('path');
const dotenv = require('dotenv');
const cors = require('cors');
const connectDB = require('./config/db');

// Load server/.env even when the server is started from the repo root
// (for example: node server/server.js).
dotenv.config({ path: path.resolve(__dirname, '.env') });

if (!process.env.JWT_SECRET) {
  console.error('JWT_SECRET must be configured');
  process.exit(1);
}

const emailProvider = process.env.RESEND_API_KEY
  ? 'Resend'
  : process.env.BREVO_API_KEY
    ? 'Brevo'
    : process.env.SMTP_HOST && process.env.SMTP_USER && process.env.SMTP_PASS
      ? 'SMTP'
      : null;

if (!emailProvider) {
  console.warn(
    'Email OTP delivery is not configured. Set BREVO_API_KEY or RESEND_API_KEY.'
  );
} else if (emailProvider === 'SMTP' && process.env.RENDER) {
  console.warn(
    'SMTP ports are blocked on Render free services. Set BREVO_API_KEY or RESEND_API_KEY.'
  );
}

if (!process.env.CHAPA_SECRET_KEY) {
  console.warn('CHAPA_SECRET_KEY is not configured; wallet top-ups will fail.');
}

const app = express();

connectDB();

const allowedOrigins = (process.env.CLIENT_ORIGINS || '')
  .split(',')
  .map((origin) => origin.trim())
  .filter(Boolean);

app.use(
  cors({
    origin(origin, callback) {
      // Native Flutter apps and server-to-server calls send no Origin header.
      if (!origin || allowedOrigins.length === 0 || allowedOrigins.includes(origin)) {
        return callback(null, true);
      }
      return callback(new Error('Not allowed by CORS'));
    },
  })
);
app.use(
  express.json({
    verify: (req, res, buf) => {
      // Chapa signs the exact request bytes, so keep them for the webhook.
      if (
        req.originalUrl.split('?')[0].replace(/\/+$/, '') === '/chapa/webhook'
      ) {
        req.rawBody = Buffer.from(buf);
      }
    }
  })
);

app.get('/', (req, res) => {
  res.json({ message: 'DiDa Transit Admin API' });
});

app.get('/health', (req, res) => {
  res.json({ status: 'ok', uptime: process.uptime() });
});

const authRoutes = require('./routes/auth');
const adminRoutes = require('./routes/admin');
const operatorRoutes = require('./routes/operator');
const authorityRoutes = require('./routes/authority');
const passengerRoutes = require('./routes/passenger');
const driverRoutes = require('./routes/driver');
const driversRoutes = require('./routes/drivers');
const paymentRoutes = require('./routes/payments');
const paymentController = require('./controllers/paymentController');

app.use('/api/auth', authRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/operator', operatorRoutes);
app.use('/api/authority', authorityRoutes);
app.use('/api/passenger', passengerRoutes);
app.use('/api/driver', driverRoutes);
app.use('/api/drivers', driversRoutes);

// Chapa payments. The webhook and return page are public; the payment API is
// JWT-protected inside routes/payments.js.
app.use('/payments', paymentRoutes);
app.post('/chapa/webhook', paymentController.webhook);
app.get('/payment-done', paymentController.paymentDone);

const errorHandler = require('./middleware/errorHandler');
app.use(errorHandler);

const PORT = process.env.PORT || 5000;
app.listen(PORT, () => {
  console.log(`Server running on port ${PORT}`);
});
