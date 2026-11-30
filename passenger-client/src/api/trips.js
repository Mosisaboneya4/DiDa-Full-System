import api from './axios';

export const getTripHistory = async () => {
  const response = await api.get('/api/passenger/trips/history');
  return response.data;
};
