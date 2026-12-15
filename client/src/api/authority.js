import api from './axios';

export const getDashboardStats = async () => {
  const response = await api.get('/api/authority/dashboard-stats');
  return response.data;
};

export const getRoutes = async () => {
  const response = await api.get('/api/authority/routes');
  return response.data;
};

export const createRoute = async (routeData) => {
  const response = await api.post('/api/authority/routes', routeData);
  return response.data;
};

export const updateRoute = async (id, routeData) => {
  const response = await api.put(`/api/authority/routes/${id}`, routeData);
  return response.data;
};

export const deleteRoute = async (id) => {
  const response = await api.delete(`/api/authority/routes/${id}`);
  return response.data;
};

export const updateFare = async (routeId, fareAmount) => {
  const response = await api.put('/api/authority/fares', { routeId, fareAmount });
  return response.data;
};

export const registerBus = async (busData) => {
  const response = await api.post('/api/authority/buses', busData);
  return response.data;
};

export const updateBus = async (id, busData) => {
  const response = await api.put(`/api/authority/buses/${id}`, busData);
  return response.data;
};

export const getAuthorityBuses = async () => {
  const response = await api.get('/api/authority/buses');
  return response.data;
};

export const getReports = async (startDate, endDate) => {
  const response = await api.get('/api/authority/reports', { params: { startDate, endDate } });
  return response.data;
};
