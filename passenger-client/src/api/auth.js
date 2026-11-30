import api from './axios';

export const register = async (fullName, email, password) => {
  const response = await api.post('/api/passenger/register', { fullName, email, password });
  return response.data;
};

export const login = async (email, password) => {
  const response = await api.post('/api/passenger/login', { email, password });
  return response.data;
};
