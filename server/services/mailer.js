const nodemailer = require('nodemailer');

const EMAIL_TIMEOUT_MS = 15000;
let transporter;

const cleanKey = (value) => String(value || '').trim();
const smtpPass = () => (process.env.SMTP_PASS || '').replace(/\s+/g, '');

const hasSmtpConfig = () =>
  Boolean(process.env.SMTP_HOST && process.env.SMTP_USER && smtpPass());

// Render's free web services block SMTP ports, so HTTPS email APIs are
// preferred there. SMTP remains supported for local or paid hosts.
const getProvider = () => {
  if (cleanKey(process.env.RESEND_API_KEY)) return 'resend';
  if (cleanKey(process.env.BREVO_API_KEY)) return 'brevo';
  if (hasSmtpConfig()) return 'smtp';
  return null;
};

const notConfigured = () => {
  const error = new Error('Email verification is not configured on the server');
  error.code = 'EMAIL_NOT_CONFIGURED';
  return error;
};

const parseFrom = () => {
  const raw = String(process.env.EMAIL_FROM || process.env.SMTP_USER || '')
    .trim()
    .replace(/^["']|["']$/g, '')
    .trim();
  const match = raw.match(/^(.*?)\s*<([^>]+)>$/);
  const email = (match ? match[2] : raw).trim();
  const name =
    (match ? match[1] : '').trim().replace(/^"|"$/g, '') || 'DiDa Transit';
  return { name, email };
};

const validEmail = (value) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);

const getTransporter = () => {
  if (transporter) return transporter;
  if (!hasSmtpConfig()) throw notConfigured();

  transporter = nodemailer.createTransport({
    host: process.env.SMTP_HOST,
    port: Number(process.env.SMTP_PORT || 587),
    secure: String(process.env.SMTP_SECURE || 'false').toLowerCase() === 'true',
    auth: { user: process.env.SMTP_USER, pass: smtpPass() },
    connectionTimeout: 15000,
    greetingTimeout: 15000,
    socketTimeout: 20000
  });

  return transporter;
};

const postJson = async (url, headers, body) => {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), EMAIL_TIMEOUT_MS);

  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json',
        ...headers
      },
      body: JSON.stringify(body),
      signal: controller.signal
    });
    const responseText = await response.text();

    if (!response.ok) {
      console.error(
        `Email API failed (${response.status}):`,
        responseText.slice(0, 1000)
      );
      const error = new Error('Email provider rejected the message');
      error.code = 'EMAIL_SEND_FAILED';
      throw error;
    }
  } catch (error) {
    if (error.code === 'EMAIL_SEND_FAILED') throw error;
    console.error(
      'Email API request failed:',
      error.name === 'AbortError' ? 'timed out' : error.message
    );
    const wrapped = new Error('Could not reach the email provider');
    wrapped.code = 'EMAIL_SEND_FAILED';
    throw wrapped;
  } finally {
    clearTimeout(timeout);
  }
};

const sendWithResend = async ({ from, to, subject, text, html }) => {
  await postJson(
    'https://api.resend.com/emails',
    { Authorization: `Bearer ${cleanKey(process.env.RESEND_API_KEY)}` },
    {
      from: `${from.name} <${from.email}>`,
      to: [to],
      subject,
      text,
      html
    }
  );
};

const sendWithBrevo = async ({ from, to, subject, text, html }) => {
  await postJson(
    'https://api.brevo.com/v3/smtp/email',
    { 'api-key': cleanKey(process.env.BREVO_API_KEY) },
    {
      sender: { name: from.name, email: from.email },
      to: [{ email: to }],
      subject,
      htmlContent: html,
      textContent: text
    }
  );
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
  const provider = getProvider();
  if (!provider) throw notConfigured();

  const from = parseFrom();
  if (provider !== 'smtp' && !validEmail(from.email)) throw notConfigured();

  const { text, html, title } = buildContent({ code, purpose, fullName });
  const subject = `${title} · DiDa`;

  if (provider === 'resend') {
    await sendWithResend({ from, to, subject, text, html });
    return;
  }

  if (provider === 'brevo') {
    await sendWithBrevo({ from, to, subject, text, html });
    return;
  }

  const fromHeader =
    process.env.EMAIL_FROM ||
    `DiDa Transit <${process.env.SMTP_USER || 'no-reply@dida.local'}>`;

  await getTransporter().sendMail({
    from: fromHeader,
    to,
    subject,
    text,
    html
  });
};

const verifyMailer = async () => {
  const provider = getProvider();
  if (!provider) throw notConfigured();

  if (provider === 'smtp') {
    await getTransporter().verify();
    return;
  }

  const from = parseFrom();
  if (!validEmail(from.email)) throw notConfigured();
};

module.exports = {
  sendOtpEmail,
  verifyMailer
};
