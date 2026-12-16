const CHAPA_API_BASE = (
  process.env.CHAPA_API_BASE || 'https://api.chapa.co/v1'
).replace(/\/+$/, '');

const REQUEST_TIMEOUT_MS = Number(process.env.CHAPA_TIMEOUT_MS) || 15000;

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
        (payload && payload.message) ||
          `Chapa request failed with status ${response.status}`,
        {
          code: 'CHAPA_REQUEST_FAILED',
          statusCode: response.status,
          details: payload
        }
      );
    }

    if (requireSuccess && (!payload || payload.status !== 'success')) {
      throw new ChapaError(
        (payload && payload.message) || 'Chapa did not accept the request',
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
  const payload = await chapaRequest('/transaction/initialize', {
    method: 'POST',
    body: JSON.stringify({
      amount: Number(amount).toFixed(2),
      currency,
      email,
      first_name: firstName,
      last_name: lastName,
      tx_ref: txRef,
      return_url: returnUrl,
      callback_url: callbackUrl,
      customization: {
        title,
        description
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
