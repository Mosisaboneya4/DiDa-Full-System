const nodemailer = require('nodemailer');

let transporter;

const getTransporter = () => {
  if (transporter) return transporter;

  const host = process.env.SMTP_HOST;
  const user = process.env.SMTP_USER;
  // Google shows app passwords with spaces; SMTP expects them without.
  const pass = (process.env.SMTP_PASS || '').replace(/\s+/g, '');

  if (!host || !user || !pass) {
    const error = new Error('Email verification is not configured on the server');
    error.code = 'EMAIL_NOT_CONFIGURED';
    throw error;
  }

  transporter = nodemailer.createTransport({
    host,
    port: Number(process.env.SMTP_PORT || 587),
    secure: String(process.env.SMTP_SECURE || 'false').toLowerCase() === 'true',
    auth: { user, pass },
    connectionTimeout: 15000,
    greetingTimeout: 15000,
    socketTimeout: 20000
  });

  return transporter;
};

const escapeHtml = (value) =>
  String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');

const buildContent = ({ code, purpose, fullName }) => {
  const isRegistration = purpose === 'register';
  const title = isRegistration ? 'Verify your email' : 'Reset your password';
  const greeting = fullName ? `Hi ${fullName},` : 'Hi,';
  const action = isRegistration
    ? 'Use this code to finish creating your DiDa passenger account.'
    : 'Use this code to reset your DiDa password.';

  const text = [
    greeting,
    '',
    action,
    '',
    `Your verification code is: ${code}`,
    '',
    'This code expires in 10 minutes.',
    'If you did not request this, you can safely ignore this email.',
    '',
    'DiDa Transit'
  ].join('\n');

  const html = `
  <div style="background:#0a0e17;padding:32px 16px;font-family:Arial,Helvetica,sans-serif;">
    <div style="max-width:480px;margin:0 auto;background:#151a24;border:1px solid #252c3a;border-radius:20px;overflow:hidden;">
      <div style="padding:28px 28px 8px;">
        <div style="display:inline-block;width:44px;height:44px;line-height:44px;text-align:center;border-radius:14px;background:#c8f31d;color:#0a0e17;font-weight:800;font-size:20px;">D</div>
        <h1 style="color:#ffffff;font-size:22px;margin:18px 0 8px;">${escapeHtml(title)}</h1>
        <p style="color:#8a93a3;font-size:14px;line-height:22px;margin:0 0 6px;">${escapeHtml(greeting)}</p>
        <p style="color:#8a93a3;font-size:14px;line-height:22px;margin:0 0 20px;">${escapeHtml(action)}</p>
        <div style="background:#0a0e17;border:1px solid #252c3a;border-radius:16px;padding:20px;text-align:center;margin-bottom:20px;">
          <div style="color:#8a93a3;font-size:12px;letter-spacing:1.6px;text-transform:uppercase;margin-bottom:8px;">Verification code</div>
          <div style="color:#ffffff;font-size:36px;font-weight:800;letter-spacing:10px;">${escapeHtml(code)}</div>
        </div>
        <p style="color:#8a93a3;font-size:13px;line-height:20px;margin:0 0 6px;">This code expires in <strong style="color:#ffffff;">10 minutes</strong>.</p>
        <p style="color:#8a93a3;font-size:12px;line-height:18px;margin:0;">If you did not request this, you can safely ignore this email.</p>
      </div>
      <div style="padding:18px 28px 26px;border-top:1px solid #252c3a;margin-top:22px;">
        <p style="color:#8a93a3;font-size:12px;margin:0;">DiDa Transit · Tap. Ride. Done.</p>
      </div>
    </div>
  </div>`;

  return { text, html, title };
};

const sendOtpEmail = async ({ to, code, purpose, fullName }) => {
  const mailer = getTransporter();
  const { text, html, title } = buildContent({ code, purpose, fullName });
  const from =
    process.env.EMAIL_FROM ||
    `DiDa Transit <${process.env.SMTP_USER || 'no-reply@dida.local'}>`;

  await mailer.sendMail({
    from,
    to,
    subject: `${title} · DiDa`,
    text,
    html
  });
};

const verifyMailer = async () => {
  await getTransporter().verify();
};

module.exports = {
  sendOtpEmail,
  verifyMailer
};
