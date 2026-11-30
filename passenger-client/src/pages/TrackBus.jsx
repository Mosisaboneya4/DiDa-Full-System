import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { getBusTracking } from '../api/tracking';

const TrackBus = () => {
  const [buses, setBuses] = useState([]);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [error, setError] = useState('');

  const fetchBuses = async (isRefresh = false) => {
    if (isRefresh) setRefreshing(true);
    try {
      const response = await getBusTracking();
      if (response.success) {
        setBuses(response.data);
        setError('');
      }
    } catch (err) {
      console.error('Failed to fetch buses:', err);
      setError('Unable to load live buses right now.');
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  useEffect(() => {
    fetchBuses();
    const interval = window.setInterval(() => fetchBuses(), 30000);
    return () => window.clearInterval(interval);
  }, []);

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  return (
    <div className="p-4">
      <div className="flex justify-between items-center mb-6">
        <div>
          <h2 className="text-2xl font-bold text-gray-800">Track a Bus</h2>
          <p className="text-sm text-gray-500">Buses online now</p>
        </div>
        <button
          onClick={() => fetchBuses(true)}
          disabled={refreshing}
          className="text-primary text-sm font-semibold hover:underline disabled:text-gray-400"
        >
          {refreshing ? 'Refreshing...' : 'Refresh'}
        </button>
      </div>

      {error && (
        <div className="bg-red-100 border border-red-400 text-red-700 px-4 py-3 rounded mb-4">
          {error}
        </div>
      )}

      {buses.length === 0 ? (
        <div className="text-center py-12 bg-white rounded-lg shadow">
          <p className="text-gray-500">No buses are online right now</p>
          <p className="text-sm text-gray-400 mt-2">Check again in a moment.</p>
        </div>
      ) : (
        <div className="space-y-4">
          {buses.map((bus) => (
            <div key={bus.busId} className="bg-white rounded-lg shadow p-5">
              <div className="flex justify-between items-start gap-3">
                <div>
                  <div className="flex items-center gap-2">
                    <span className="w-2.5 h-2.5 rounded-full bg-green-500" />
                    <h3 className="font-bold text-lg text-gray-800">{bus.plateNumber}</h3>
                  </div>
                  <p className="text-sm text-gray-600 mt-2">
                    {bus.route?.routeName || 'Route not assigned'}
                  </p>
                  {bus.route && (
                    <p className="text-sm text-gray-500">
                      {bus.route.startStop} → {bus.route.endStop}
                    </p>
                  )}
                  <p className="text-xs text-gray-400 mt-2">Driver: {bus.driverName}</p>
                  <p className="text-xs text-gray-400">
                    Updated: {bus.lastLocationUpdate
                      ? new Date(bus.lastLocationUpdate).toLocaleTimeString()
                      : 'Just now'}
                  </p>
                </div>
                {bus.route?.fareAmount != null && (
                  <span className="text-sm font-semibold text-primary whitespace-nowrap">
                    ETB {Number(bus.route.fareAmount).toFixed(2)}
                  </span>
                )}
              </div>

              {bus.location?.latitude != null && bus.location?.longitude != null && (
                <a
                  href={`https://www.google.com/maps/search/?api=1&query=${bus.location.latitude},${bus.location.longitude}`}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-block mt-4 text-sm font-semibold text-primary hover:underline"
                >
                  View latest location on map →
                </a>
              )}
            </div>
          ))}
        </div>
      )}

      <Link to="/home" className="block text-center text-primary text-sm font-semibold mt-6">
        Back to Home
      </Link>
    </div>
  );
};

export default TrackBus;
