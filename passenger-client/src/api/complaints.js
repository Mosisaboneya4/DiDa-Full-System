import api from './axios';

export const createComplaint = async (description) => {
  const response = await api.post('/api/passenger/complaint', { description });
  return response.data;
};

export const getMyComplaints = async () => {
  const response = await api.get('/api/passenger/complaints');
  return response.data;
};
