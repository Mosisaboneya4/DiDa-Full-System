import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { registerCard } from '../api/cards';

const AddCard = () => {
  const [cardUID, setCardUID] = useState('');
  const [nickname, setNickname] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const navigate = useNavigate();

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setLoading(true);

    try {
      const response = await registerCard({ cardUID, nickname });
      if (response.success) {
        navigate('/cards');
      } else {
        setError(response.message || 'Failed to register card');
      }
    } catch (err) {
      setError(err.response?.data?.message || 'An error occurred');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="p-4">
      <button
        onClick={() => navigate('/cards')}
        className="text-gray-600 hover:text-gray-800 mb-4"
      >
        ← Back to My Cards
      </button>

      <h2 className="text-2xl font-bold text-gray-800 mb-6">Add New Card</h2>

      <div className="bg-white rounded-lg shadow p-6">
        {error && (
          <div className="bg-red-100 border border-red-400 text-red-700 px-4 py-3 rounded mb-4">
            {error}
          </div>
        )}

        <form onSubmit={handleSubmit}>
          <div className="mb-4">
            <label htmlFor="cardUID" className="block text-gray-700 text-sm font-semibold mb-2">
              Card UID
            </label>
            <input
              type="text"
              id="cardUID"
              value={cardUID}
              onChange={(e) => setCardUID(e.target.value.toUpperCase())}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
              placeholder="Enter card UID (e.g., 04:A3:B2:C1:D0:E5:F6)"
              required
            />
            <p className="text-xs text-gray-500 mt-1">
              Tap your NFC card to your phone to read the UID, or enter it manually.
              The card becomes active immediately and shares your wallet balance.
            </p>
          </div>

          <div className="mb-6">
            <label htmlFor="nickname" className="block text-gray-700 text-sm font-semibold mb-2">
              Nickname (optional)
            </label>
            <input
              type="text"
              id="nickname"
              value={nickname}
              onChange={(e) => setNickname(e.target.value)}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
              placeholder="e.g., My Blue Card"
            />
          </div>

          <button
            type="submit"
            disabled={loading}
            className="w-full bg-primary text-white py-2 px-4 rounded-lg hover:bg-green-700 transition-colors disabled:bg-gray-400"
          >
            {loading ? 'Registering...' : 'Register Card'}
          </button>
        </form>
      </div>
    </div>
  );
};

export default AddCard;
