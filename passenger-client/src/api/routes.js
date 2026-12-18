import api from './axios';

export const getRoutes = async () => {
  const response = await api.get('/api/passenger/routes');
  return response.data;
};
