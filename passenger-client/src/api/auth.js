import api from './axios';

export const requestRegistrationOtp = async ({ fullName, email, password }) => {
  const response = await api.post('/api/passenger/register/request-otp', {
    fullName,
    email,
    password,
  });
  return response.data;
};

export const verifyRegistrationOtp = async ({ email, code }) => {
  const response = await api.post('/api/passenger/register/verify-otp', {
    email,
    code,
  });
  return response.data;
};

export const login = async (email, password) => {
  const response = await api.post('/api/passenger/login', { email, password });
  return response.data;
};
