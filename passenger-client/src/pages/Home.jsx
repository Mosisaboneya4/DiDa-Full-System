import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { getBalance } from '../api/wallet';
import { getCards } from '../api/cards';
import { getNotifications } from '../api/notifications';
import { useAuth } from '../context/AuthContext';

const Home = () => {
  const [balance, setBalance] = useState(0);
  const [cards, setCards] = useState([]);
  const [unreadCount, setUnreadCount] = useState(0);
  const [loading, setLoading] = useState(true);
  const navigate = useNavigate();
  const { user } = useAuth();

  useEffect(() => {
    const fetchData = async () => {
      try {
        const [balanceRes, cardsRes, notificationsRes] = await Promise.all([
          getBalance(),
          getCards(),
          getNotifications()
        ]);
        if (balanceRes.success) setBalance(balanceRes.data.balance);
        if (cardsRes.success) setCards(cardsRes.data);
        if (notificationsRes.success) setUnreadCount(notificationsRes.unreadCount || 0);
      } catch (error) {
        console.error('Failed to fetch data:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchData();
  }, []);

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  const primaryCard = cards[0];

  return (
    <div className="p-4">
      <div className="flex justify-between items-start mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-800">
            Welcome, {user?.fullName || 'Passenger'}
          </h1>
          <p className="text-gray-600">Ready to ride with DiDa Transit</p>
        </div>
        <button
          onClick={() => navigate('/notifications')}
          className="relative text-2xl"
          aria-label="Notifications"
        >
          🔔
          {unreadCount > 0 && (
            <span className="absolute -top-1 -right-1 min-w-5 h-5 px-1 rounded-full bg-red-600 text-white text-xs flex items-center justify-center">
              {unreadCount}
            </span>
          )}
        </button>
      </div>

      <div className="bg-gradient-to-r from-primary to-green-600 rounded-lg shadow-lg p-6 text-white mb-6">
        <p className="text-sm opacity-90">Wallet Balance</p>
        <p className="text-4xl font-bold mt-2">ETB {Number(balance).toFixed(2)}</p>
        <button
          onClick={() => navigate('/wallet')}
          className="mt-4 bg-white text-primary px-4 py-2 rounded-lg font-semibold hover:bg-gray-100 transition-colors"
        >
          Top Up
        </button>
      </div>

      <div className="bg-white rounded-lg shadow p-6 mb-6">
        <div className="flex justify-between items-center mb-4">
          <h3 className="font-semibold text-lg text-gray-800">Primary Card</h3>
          <button
            onClick={() => navigate('/cards')}
            className="text-primary text-sm font-semibold hover:underline"
          >
            View All
          </button>
        </div>
        {primaryCard ? (
          <div className="flex items-center justify-between bg-gray-50 rounded-lg p-4">
            <div>
              <p className="font-medium text-gray-800">{primaryCard.nickname || 'My Card'}</p>
              <p className="text-sm text-gray-500 font-mono">
                Print number: {primaryCard.printNumber || primaryCard.cardUID}
              </p>
              <p className="text-xs text-gray-400 mt-1">Primary card</p>
            </div>
            <span className="text-green-600 text-sm font-semibold">Active</span>
          </div>
        ) : (
          <div className="text-center py-4">
            <p className="text-gray-500 mb-2">No cards registered</p>
            <button
              onClick={() => navigate('/cards')}
              className="text-primary font-semibold hover:underline"
            >
              Add Card
            </button>
          </div>
        )}
      </div>

      <div className="grid grid-cols-2 gap-4">
        <button
          onClick={() => navigate('/cards')}
          className="bg-white rounded-lg shadow p-4 text-left hover:shadow-md transition-shadow"
        >
          <div className="text-2xl mb-2">💳</div>
          <p className="font-semibold text-gray-800">My Cards</p>
          <p className="text-sm text-gray-500">{cards.length} active card(s)</p>
        </button>
        <button
          onClick={() => navigate('/trips')}
          className="bg-white rounded-lg shadow p-4 text-left hover:shadow-md transition-shadow"
        >
          <div className="text-2xl mb-2">🚌</div>
          <p className="font-semibold text-gray-800">History</p>
          <p className="text-sm text-gray-500">View past rides</p>
        </button>
        <button
          onClick={() => navigate('/track')}
          className="bg-white rounded-lg shadow p-4 text-left hover:shadow-md transition-shadow"
        >
          <div className="text-2xl mb-2">📍</div>
          <p className="font-semibold text-gray-800">Track Bus</p>
          <p className="text-sm text-gray-500">Live bus locations</p>
        </button>
        <button
          onClick={() => navigate('/routes')}
          className="bg-white rounded-lg shadow p-4 text-left hover:shadow-md transition-shadow"
        >
          <div className="text-2xl mb-2">🗺️</div>
          <p className="font-semibold text-gray-800">Bus Routes</p>
          <p className="text-sm text-gray-500">Routes and fares</p>
        </button>
        <button
          onClick={() => navigate('/notifications')}
          className="bg-white rounded-lg shadow p-4 text-left hover:shadow-md transition-shadow"
        >
          <div className="text-2xl mb-2">🔔</div>
          <p className="font-semibold text-gray-800">Notifications</p>
          <p className="text-sm text-gray-500">
            {unreadCount > 0 ? `${unreadCount} unread` : 'All caught up'}
          </p>
        </button>
      </div>

      <button
        onClick={() => navigate('/complaints')}
        className="mt-4 w-full bg-white rounded-lg shadow p-4 text-left hover:shadow-md transition-shadow"
      >
        <p className="font-semibold text-gray-800">Help & Complaints</p>
        <p className="text-sm text-gray-500">Report a fare, card, or bus issue</p>
      </button>
    </div>
  );
};

export default Home;
