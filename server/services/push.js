const crypto = require('crypto');
const Device = require('../models/Device');

const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
const TOKEN_URL = 'https://oauth2.googleapis.com/token';

let cachedAccessToken = null;

// Push is optional. When no Firebase service account is configured the server
// keeps notifications queued and the passenger app pulls them on reconnect.
const readServiceAccount = () => {
  if (process.env.FCM_SERVICE_ACCOUNT) {
    try {
      return JSON.parse(process.env.FCM_SERVICE_ACCOUNT);
    } catch (error) {
      console.error('[push] FCM_SERVICE_ACCOUNT is not valid JSON:', error.message);
      return null;
    }
  }

  const projectId = process.env.FCM_PROJECT_ID;
  const clientEmail = process.env.FCM_CLIENT_EMAIL;
  const privateKey = process.env.FCM_PRIVATE_KEY
    ? process.env.FCM_PRIVATE_KEY.replace(/\\n/g, '\n')
    : '';

  if (!projectId || !clientEmail || !privateKey) {
    return null;
  }

  return {
    project_id: projectId,
    client_email: clientEmail,
    private_key: privateKey
  };
};

const isConfigured = () => Boolean(readServiceAccount());

const base64url = (value) => Buffer.from(value).toString('base64url');

const getAccessToken = async (account) => {
  if (cachedAccessToken && cachedAccessToken.expiresAt > Date.now() + 60 * 1000) {
    return cachedAccessToken.value;
  }

  const issuedAt = Math.floor(Date.now() / 1000);
  const header = base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64url(JSON.stringify({
    iss: account.client_email,
    scope: FCM_SCOPE,
    aud: TOKEN_URL,
    iat: issuedAt,
    exp: issuedAt + 3600
  }));

  const signer = crypto.createSign('RSA-SHA256');
  signer.update(`${header}.${claim}`);
  const signature = signer.sign(account.private_key, 'base64url');
  const assertion = `${header}.${claim}.${signature}`;

  const response = await fetch(TOKEN_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion
    }).toString()
  });

  if (!response.ok) {
    const detail = await response.text();
    throw new Error(`FCM OAuth failed (${response.status}): ${detail.slice(0, 200)}`);
  }

  const data = await response.json();
  cachedAccessToken = {
    value: data.access_token,
    expiresAt: Date.now() + (Number(data.expires_in) || 3600) * 1000
  };
  return cachedAccessToken.value;
};

const isInvalidTokenError = (status, detail) =>
  status === 404 ||
  /UNREGISTERED|INVALID_ARGUMENT|registration token is not a valid/i.test(detail);

const removeDevice = async (token) => {
  try {
    await Device.deleteOne({ token });
  } catch (error) {
    console.error('[push] Could not remove stale device:', error.message);
  }
};

const sendOne = async (account, accessToken, token, payload) => {
  const body = {
    message: {
      token,
      notification: {
        title: payload.title,
        body: payload.body
      },
      data: Object.fromEntries(
        Object.entries(payload.data || {}).map(([key, value]) => [key, String(value)])
      ),
      android: {
        priority: 'high',
        notification: { channel_id: 'dida_notifications' }
      }
    }
  };

  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(body)
    }
  );

  if (response.ok) {
    return { ok: true };
  }

  const detail = await response.text();
  if (isInvalidTokenError(response.status, detail)) {
    await removeDevice(token);
  }
  return { ok: false, detail };
};

// Sends a notification to every registered token. Returns counts so callers
// can record whether the push went out or stayed queued for the next sync.
const sendPush = async (tokens, payload) => {
  const uniqueTokens = [...new Set((tokens || []).filter(Boolean))];
  if (uniqueTokens.length === 0) {
    return { sent: 0, failed: 0, skipped: 0 };
  }

  const account = readServiceAccount();
  if (!account) {
    return { sent: 0, failed: 0, skipped: uniqueTokens.length };
  }

  let accessToken;
  try {
    accessToken = await getAccessToken(account);
  } catch (error) {
    console.error('[push] Could not authenticate with FCM:', error.message);
    return { sent: 0, failed: uniqueTokens.length, skipped: 0 };
  }

  const results = await Promise.all(
    uniqueTokens.map(async (token) => {
      try {
        return await sendOne(account, accessToken, token, payload);
      } catch (error) {
        return { ok: false, detail: error.message };
      }
    })
  );

  const sent = results.filter((result) => result.ok).length;
  const failed = results.length - sent;
  if (failed > 0) {
    console.error('[push] Some notifications were not delivered:', failed);
  }

  return { sent, failed, skipped: 0 };
};

module.exports = { isConfigured, sendPush };
