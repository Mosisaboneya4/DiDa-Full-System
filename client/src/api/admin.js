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

export const getBackups = async () => {
  const response = await api.get('/api/admin/backups');
  return response.data;
};

export const createBackup = async () => {
  const response = await api.post('/api/admin/backups');
  return response.data;
};

export const deleteBackup = async (id) => {
  const response = await api.delete(`/api/admin/backups/${id}`);
  return response.data;
};

export const downloadBackup = async (id, fallbackFilename) => {
  const response = await api.get(`/api/admin/backups/${id}/download`, {
    responseType: 'blob',
  });

  const disposition = response.headers?.['content-disposition'] || '';
  const match = /filename="?([^";]+)"?/i.exec(disposition);
  const filename = match
    ? match[1]
    : fallbackFilename || `dida-backup-${id}.json`;

  return { blob: response.data, filename };
};
