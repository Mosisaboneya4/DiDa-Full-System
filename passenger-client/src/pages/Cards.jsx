import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { getCards, deleteCard } from '../api/cards';
import { getBalance } from '../api/wallet';

const Cards = () => {
  const [cards, setCards] = useState([]);
  const [balance, setBalance] = useState(0);
  const [loading, setLoading] = useState(true);
  const navigate = useNavigate();

  const fetchCards = async () => {
    try {
      const [cardsRes, balanceRes] = await Promise.all([getCards(), getBalance()]);
      if (cardsRes.success) setCards(cardsRes.data);
      if (balanceRes.success) setBalance(balanceRes.data.balance);
    } catch (error) {
      console.error('Failed to fetch cards:', error);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchCards();
  }, []);

  const handleDelete = async (id) => {
    if (!window.confirm('Are you sure you want to deactivate this card?')) return;

    try {
      const response = await deleteCard(id);
      if (response.success) {
        setCards((current) => current.filter((card) => card._id !== id));
      }
    } catch (error) {
      console.error('Failed to delete card:', error);
      alert('Failed to deactivate card');
    }
  };

  const maskCardUID = (uid) => {
    if (!uid) return '';
    if (uid.length <= 8) return uid;
    return uid.substring(0, 4) + '****' + uid.substring(uid.length - 4);
  };

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  return (
    <div className="p-4">
      <div className="flex justify-between items-center mb-6">
        <h2 className="text-2xl font-bold text-gray-800">My Cards</h2>
        <button
          onClick={() => navigate('/add-card')}
          className="bg-primary text-white px-4 py-2 rounded-lg hover:bg-green-700 transition-colors"
        >
          + Add New Card
        </button>
      </div>

      <div className="bg-gradient-to-r from-primary to-green-600 rounded-lg shadow-lg p-6 text-white mb-6">
        <p className="text-sm opacity-90">Wallet Balance</p>
        <p className="text-4xl font-bold mt-2">ETB {Number(balance).toFixed(2)}</p>
        <p className="text-xs opacity-90 mt-3">
          All your cards draw from this one wallet.
        </p>
        <button
          onClick={() => navigate('/wallet')}
          className="mt-4 bg-white text-primary px-4 py-2 rounded-lg font-semibold hover:bg-gray-100 transition-colors"
        >
          Top Up
        </button>
      </div>

      {cards.length === 0 ? (
        <div className="text-center py-12 bg-white rounded-lg shadow">
          <p className="text-gray-500">No cards registered yet</p>
          <button
            onClick={() => navigate('/add-card')}
            className="mt-4 text-primary font-semibold hover:underline"
          >
            Add your first card
          </button>
        </div>
      ) : (
        <div className="grid gap-4">
          {cards.map((card) => (
            <div key={card._id} className="bg-white rounded-lg shadow p-6">
              <div className="flex justify-between items-start">
                <div>
                  <h3 className="font-semibold text-lg text-gray-800">
                    {card.nickname || 'My Card'}
                  </h3>
                  <p className="text-sm text-gray-500 mt-1 font-mono">
                    UID: {maskCardUID(card.cardUID)}
                  </p>
                  <p className="text-xs text-gray-400 mt-1">
                    Registered: {new Date(card.registeredAt).toLocaleDateString()}
                  </p>
                  <span className="inline-block mt-3 text-xs font-semibold px-2 py-1 rounded-full bg-green-100 text-green-800">
                    Active
                  </span>
                </div>
                <button
                  onClick={() => handleDelete(card._id)}
                  className="text-red-600 hover:text-red-800 text-sm"
                >
                  Deactivate
                </button>
              </div>
            </div>
          ))}
        </div>
      )}

      <p className="text-xs text-gray-500 mt-4 text-center">
        Register a new card to tap and pay for any ride.
      </p>
    </div>
  );
};

export default Cards;
