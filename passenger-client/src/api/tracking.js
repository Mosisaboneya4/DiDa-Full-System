import api from './axios';

export const getBusTracking = async () => {
  const response = await api.get('/api/passenger/bus/track');
  return response.data;
};
