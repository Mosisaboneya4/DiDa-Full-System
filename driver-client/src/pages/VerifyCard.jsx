import React, { useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { verifyCard, getAssignedRoute } from '../api/driver';

const RESULT_DISPLAY_MS = 2000;

const VerifyCard = () => {
  const [cardUID, setCardUID] = useState('');
  const [result, setResult] = useState(null);
  const [loading, setLoading] = useState(false);
  const [driver, setDriver] = useState(null);
  const inputRef = useRef(null);
  const timerRef = useRef(null);
  const navigate = useNavigate();

  const bus = driver?.assignedBusId;
  const route = bus?.assignedRouteId;

  useEffect(() => {
    const fetchRoute = async () => {
      try {
        const response = await getAssignedRoute();
        if (response.success) {
          setDriver(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch route:', error);
      }
    };

    fetchRoute();
    inputRef.current?.focus();

    return () => {
      if (timerRef.current) window.clearTimeout(timerRef.current);
    };
  }, []);

  useEffect(() => {
    if (!result) {
      inputRef.current?.focus();
    }
  }, [result]);

  const resetReader = () => {
    setResult(null);
    setCardUID('');
    window.setTimeout(() => inputRef.current?.focus(), 0);
  };

  const handleSubmit = async (e) => {
    e.preventDefault();

    const uid = cardUID.trim();
    if (!uid || loading) return;

    setLoading(true);
    setResult(null);
    setCardUID('');

    try {
      const response = await verifyCard(uid);
      setResult(response);
    } catch (error) {
      setResult({
        valid: false,
        reason: error.response?.data?.message || 'Unable to verify card'
      });
    } finally {
      setLoading(false);
      if (timerRef.current) window.clearTimeout(timerRef.current);
      timerRef.current = window.setTimeout(resetReader, RESULT_DISPLAY_MS);
    }
  };

  return (
    <div className="min-h-screen bg-gray-100 p-4">
      <div className="max-w-md mx-auto">
        <div className="flex justify-between items-center mb-6">
          <h2 className="text-2xl font-bold text-gray-800">Verify Card</h2>
          <button
            onClick={() => navigate('/dashboard')}
            className="text-gray-600 hover:text-gray-800"
          >
            Dashboard
          </button>
        </div>

        <div className="bg-white rounded-lg shadow p-4 mb-4">
          <p className="text-sm text-gray-600">Assigned Route</p>
          <p className="font-semibold text-primary">
            {route?.routeName || 'No route assigned'}
          </p>
          <p className="text-sm text-gray-500 mt-1">
            Fare: {route ? `ETB ${Number(route.fareAmount).toFixed(2)}` : 'N/A'}
          </p>
          {bus && (
            <p className="text-xs text-gray-400 mt-1">Bus: {bus.plateNumber}</p>
          )}
        </div>

        <div className="bg-white rounded-lg shadow p-6">
          <form onSubmit={handleSubmit}>
            <label htmlFor="cardUID" className="block text-gray-700 text-sm font-semibold mb-3 text-center">
              Tap the passenger's NFC card
            </label>
            <input
              ref={inputRef}
              type="text"
              id="cardUID"
              value={cardUID}
              onChange={(e) => setCardUID(e.target.value.toUpperCase())}
              onBlur={() => {
                if (!result) {
                  window.setTimeout(() => inputRef.current?.focus(), 50);
                }
              }}
              className="w-full px-4 py-8 text-3xl text-center font-mono tracking-widest border-4 border-primary rounded-xl focus:outline-none focus:ring-4 focus:ring-green-200 uppercase"
              placeholder="Waiting for card..."
              autoFocus
              autoComplete="off"
              autoCorrect="off"
              autoCapitalize="characters"
              spellCheck={false}
            />
            <p className="text-xs text-gray-500 mt-3 text-center">
              The reader types the UID and presses Enter. You can also type it manually for testing.
            </p>
            {loading && (
              <p className="mt-4 text-center font-semibold text-primary">Reading card...</p>
            )}
          </form>
        </div>
      </div>

      {result && (
        <div
          className={`fixed inset-0 z-50 flex flex-col items-center justify-center px-6 text-white ${
            result.valid ? 'bg-green-600' : 'bg-red-600'
          }`}
          role="status"
          aria-live="assertive"
        >
          <div className="text-[9rem] leading-none font-bold">
            {result.valid ? '✓' : '✕'}
          </div>
          {result.valid ? (
            <>
              <p className="text-4xl font-bold mt-4 text-center">
                {result.passengerName}
              </p>
              <p className="text-2xl mt-4">Fare charged: ETB {Number(result.fareAmount).toFixed(2)}</p>
              <p className="text-lg mt-2 opacity-90">
                Remaining balance: ETB {Number(result.remainingBalance).toFixed(2)}
              </p>
            </>
          ) : (
            <>
              <p className="text-3xl font-bold mt-4 text-center">{result.reason}</p>
              <p className="text-lg mt-3 opacity-90">Please try again or contact support.</p>
            </>
          )}
        </div>
      )}
    </div>
  );
};

export default VerifyCard;
