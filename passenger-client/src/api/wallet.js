import api from './axios';

export const getBalance = async () => {
  const response = await api.get('/api/passenger/wallet/balance');
  return response.data;
};

export const topUp = async (amount) => {
  const response = await api.post('/api/passenger/wallet/topup', { amount });
  return response.data;
};

export const getTransactions = async () => {
  const response = await api.get('/api/passenger/wallet/transactions');
  return response.data;
};
