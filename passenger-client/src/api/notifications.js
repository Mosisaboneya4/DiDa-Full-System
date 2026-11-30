import api from './axios';

export const getNotifications = async () => {
  const response = await api.get('/api/passenger/notifications');
  return response.data;
};

export const markNotificationsRead = async () => {
  const response = await api.put('/api/passenger/notifications/read');
  return response.data;
};
