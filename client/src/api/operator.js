import api from './axios';

export const getDashboardStats = async () => {
  const response = await api.get('/api/operator/dashboard-stats');
  return response.data;
};

export const getBuses = async () => {
  const response = await api.get('/api/operator/buses');
  return response.data;
};

export const updateBus = async (id, busData) => {
  const response = await api.put(`/api/operator/buses/${id}`, busData);
  return response.data;
};

export const getDrivers = async () => {
  const response = await api.get('/api/operator/drivers');
  return response.data;
};

export const createDriver = async (driverData) => {
  const response = await api.post('/api/operator/drivers', driverData);
  return response.data;
};

export const assignDriverToBus = async (driverId, busId) => {
  const response = await api.post('/api/operator/assign-driver', { driverId, busId });
  return response.data;
};

export const getRevenue = async () => {
  const response = await api.get('/api/operator/revenue');
  return response.data;
};

export const getComplaints = async () => {
  const response = await api.get('/api/operator/complaints');
  return response.data;
};

export const updateComplaint = async (id, complaintData) => {
  const response = await api.put(`/api/operator/complaints/${id}`, complaintData);
  return response.data;
};
