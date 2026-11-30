import api from './axios';

export const login = async (email, password) => {
  const response = await api.post('/api/driver/login', { email, password });
  return response.data;
};
