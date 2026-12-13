import api from './axios';

export const getDashboardStats = async () => {
  const response = await api.get('/api/admin/dashboard-stats');
  return response.data;
};

export const getUsers = async () => {
  const response = await api.get('/api/admin/users');
  return response.data;
};

export const createUser = async (userData) => {
  const response = await api.post('/api/admin/users', userData);
  return response.data;
};

export const updateUser = async (id, userData) => {
  const response = await api.put(`/api/admin/users/${id}`, userData);
  return response.data;
};

export const deleteUser = async (id) => {
  const response = await api.delete(`/api/admin/users/${id}`);
  return response.data;
};

export const getNfcCards = async () => {
  const response = await api.get('/api/admin/nfc-cards');
  return response.data;
};

export const createNfcCard = async (cardData) => {
  const response = await api.post('/api/admin/nfc-cards', cardData);
  return response.data;
};

export const getConfig = async () => {
  const response = await api.get('/api/admin/config');
  return response.data;
};

export const updateConfig = async (config) => {
  const response = await api.put('/api/admin/config', config);
  return response.data;
};
