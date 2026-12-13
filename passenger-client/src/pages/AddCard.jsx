import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { registerCard } from '../api/cards';

const AddCard = () => {
  const [printNumber, setPrintNumber] = useState('');
  const [nickname, setNickname] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const navigate = useNavigate();

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setLoading(true);

    try {
      const response = await registerCard({ printNumber, nickname });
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
            <label htmlFor="printNumber" className="block text-gray-700 text-sm font-semibold mb-2">
              Print number
            </label>
            <input
              type="text"
              id="printNumber"
              value={printNumber}
              onChange={(e) => setPrintNumber(e.target.value.toUpperCase())}
              className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
              placeholder="Enter the print number printed on the card (e.g., NFC-1A2B3C4D5E6F)"
              required
            />
            <p className="text-xs text-gray-500 mt-1">
              Use the print number the admin assigned to your card. Only cards
              registered by an admin can be linked, and the card shares your
              wallet balance.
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
