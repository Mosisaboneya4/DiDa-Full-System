import api from './axios';

const profilePaths = {
  admin: '/api/admin/profile',
  bus_operator: '/api/operator/profile',
  transport_authority: '/api/authority/profile',
  driver: '/api/driver/profile',
};

const pathFor = (role) => profilePaths[role] || profilePaths.admin;

export const getProfile = async (role) => {
  const response = await api.get(pathFor(role));
  return response.data;
};

export const updateProfile = async (role, profile) => {
  const response = await api.put(pathFor(role), profile);
  return response.data;
};
