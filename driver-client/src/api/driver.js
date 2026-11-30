import api from './axios';

export const verifyCard = async (cardUID) => {
  const response = await api.post('/api/driver/verify-card', { cardUID });
  return response.data;
};

export const goOnline = async () => {
  const response = await api.post('/api/driver/go-online');
  return response.data;
};

export const goOffline = async () => {
  const response = await api.post('/api/driver/go-offline');
  return response.data;
};

export const updateLocation = async (latitude, longitude) => {
  const response = await api.post('/api/driver/location', { latitude, longitude });
  return response.data;
};

export const getTripSummary = async () => {
  const response = await api.get('/api/driver/trip-summary');
  return response.data;
};

export const getAssignedRoute = async () => {
  const response = await api.get('/api/driver/assigned-route');
  return response.data;
};
