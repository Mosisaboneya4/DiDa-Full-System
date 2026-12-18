const CHAPA_API_BASE = (
  process.env.CHAPA_API_BASE || 'https://api.chapa.co/v1'
).replace(/\/+$/, '');

const REQUEST_TIMEOUT_MS = Number(process.env.CHAPA_TIMEOUT_MS) || 15000;

// Chapa validates these fields and rejects the whole request when exceeded.
const LIMITS = {
  title: 16,
  description: 100,
  name: 30,
  email: 50
};

class ChapaError extends Error {
  constructor(message, { code = 'CHAPA_ERROR', statusCode, details } = {}) {
    super(message);
    this.name = 'ChapaError';
    this.code = code;
    this.statusCode = statusCode;
    this.details = details;
  }
}

const getSecretKey = () => {
  const secretKey = process.env.CHAPA_SECRET_KEY;
  if (!secretKey) {
    throw new ChapaError('Chapa is not configured on the server', {
      code: 'CHAPA_NOT_CONFIGURED'
    });
  }
  return secretKey;
};

const describe = (value) => {
  if (Array.isArray(value)) {
    return value.map(describe).filter(Boolean).join(', ');
  }
  if (value && typeof value === 'object') {
    return Object.entries(value)
      .map(([key, item]) => {
        const text = describe(item);
        return text ? `${key}: ${text}` : '';
      })
      .filter(Boolean)
      .join('; ');
  }
  return value === null || value === undefined ? '' : String(value).trim();
};

// Chapa sometimes returns validation errors as an object instead of a string.
const extractMessage = (payload, fallback) => {
  const message = describe(payload && payload.message);
  if (message) return message;
  const errors = describe(payload && payload.errors);
  if (errors) return errors;
  return fallback;
};

const plainText = (value, maxLength, fallback = '') => {
  const text = String(value || '')
    .replace(/[^A-Za-z0-9 ._-]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, maxLength)
    .trim();
  return text || fallback;
};

const safeEmail = (value) => {
  const email = String(value || '').trim();
  if (email.length > LIMITS.email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return '';
  }
  return email;
};

const chapaRequest = async (path, options = {}, { requireSuccess = true } = {}) => {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);

  try {
    const response = await fetch(`${CHAPA_API_BASE}${path}`, {
      ...options,
      headers: {
        Authorization: `Bearer ${getSecretKey()}`,
        'Content-Type': 'application/json',
        ...(options.headers || {})
      },
      signal: controller.signal
    });

    let payload = null;
    try {
      payload = await response.json();
    } catch (_) {
      payload = null;
    }

    if (!response.ok) {
      throw new ChapaError(
        extractMessage(
          payload,
          `Chapa request failed with status ${response.status}`
        ),
        {
          code: 'CHAPA_REQUEST_FAILED',
          statusCode: response.status,
          details: payload
        }
      );
    }

    if (requireSuccess && (!payload || payload.status !== 'success')) {
      throw new ChapaError(
        extractMessage(payload, 'Chapa did not accept the request'),
        {
          code: 'CHAPA_REQUEST_FAILED',
          statusCode: response.status,
          details: payload
        }
      );
    }

    return payload;
  } catch (error) {
    if (error.name === 'AbortError') {
      throw new ChapaError('Chapa request timed out', {
        code: 'CHAPA_TIMEOUT'
      });
    }
    if (error instanceof ChapaError) throw error;
    throw new ChapaError(error.message || 'Could not reach Chapa', {
      code: 'CHAPA_NETWORK_ERROR'
    });
  } finally {
    clearTimeout(timeout);
  }
};

const initializeTransaction = async ({
  amount,
  currency = 'ETB',
  email,
  firstName,
  lastName,
  txRef,
  returnUrl,
  callbackUrl,
  title,
  description
}) => {
  const validEmail = safeEmail(email);
  const payload = await chapaRequest('/transaction/initialize', {
    method: 'POST',
    body: JSON.stringify({
      amount: Number(amount).toFixed(2),
      currency,
      ...(validEmail ? { email: validEmail } : {}),
      first_name: plainText(firstName, LIMITS.name, 'DiDa'),
      last_name: plainText(lastName, LIMITS.name, 'Passenger'),
      tx_ref: txRef,
      return_url: returnUrl,
      callback_url: callbackUrl,
      customization: {
        title: plainText(title, LIMITS.title, 'DiDa'),
        description: plainText(
          description,
          LIMITS.description,
          'Wallet top-up'
        )
      }
    })
  });

  const checkoutUrl = payload && payload.data && payload.data.checkout_url;
  if (!checkoutUrl) {
    throw new ChapaError('Chapa did not return a checkout URL', {
      code: 'CHAPA_BAD_RESPONSE',
      details: payload
    });
  }

  return { checkoutUrl, raw: payload };
};

const verifyTransaction = async (txRef) => {
  const payload = await chapaRequest(
    `/transaction/verify/${encodeURIComponent(txRef)}`,
    { method: 'GET' },
    { requireSuccess: false }
  );

  const data = payload && payload.data;
  if (!data) {
    throw new ChapaError('Chapa did not return transaction details', {
      code: 'CHAPA_BAD_RESPONSE',
      details: payload
    });
  }

  return data;
};

module.exports = {
  ChapaError,
  initializeTransaction,
  verifyTransaction
};
