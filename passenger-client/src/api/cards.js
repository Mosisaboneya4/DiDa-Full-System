import api from './axios';

export const getCards = async () => {
  const response = await api.get('/api/passenger/cards');
  return response.data;
};

export const registerCard = async (cardData) => {
  const response = await api.post('/api/passenger/cards/register', cardData);
  return response.data;
};

export const deleteCard = async (id) => {
  const response = await api.delete(`/api/passenger/cards/${id}`);
  return response.data;
};
