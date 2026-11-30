import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { getTripSummary } from '../api/driver';

const Trips = () => {
  const [summary, setSummary] = useState(null);
  const [loading, setLoading] = useState(true);
  const navigate = useNavigate();

  useEffect(() => {
    const fetchSummary = async () => {
      try {
        const response = await getTripSummary();
        if (response.success) {
          setSummary(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch trip summary:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchSummary();
  }, []);

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  return (
    <div className="p-4">
      <button
        onClick={() => navigate('/dashboard')}
        className="text-gray-600 hover:text-gray-800 mb-4"
      >
        ← Back to Dashboard
      </button>

      <h2 className="text-2xl font-bold text-gray-800 mb-1">Today's Trip Summary</h2>
      <p className="text-sm text-gray-500 mb-6">
        {summary?.date ? new Date(summary.date).toLocaleDateString() : new Date().toLocaleDateString()}
      </p>

      <div className="grid grid-cols-2 gap-4 mb-6">
        <div className="bg-white rounded-lg shadow p-6">
          <p className="text-sm text-gray-600">Completed Taps</p>
          <p className="text-3xl font-bold text-primary">{summary?.totalTrips || 0}</p>
        </div>
        <div className="bg-white rounded-lg shadow p-6">
          <p className="text-sm text-gray-600">Total Revenue</p>
          <p className="text-3xl font-bold text-primary">
            ETB {Number(summary?.totalRevenue || 0).toFixed(2)}
          </p>
        </div>
      </div>

      <div className="bg-white rounded-lg shadow p-6">
        <h3 className="font-semibold text-lg text-gray-800 mb-4">Recent Trips</h3>
        {summary?.recentTrips?.length === 0 ? (
          <p className="text-gray-500">No trips yet</p>
        ) : (
          <div className="space-y-3">
            {summary?.recentTrips?.map((trip) => (
              <div key={trip._id} className="flex justify-between items-center py-2 border-b border-gray-100 last:border-0">
                <div>
                  <p className="font-medium text-gray-800">
                    {trip.routeId?.routeName || 'Unknown Route'}
                  </p>
                  <p className="text-xs text-gray-500">{new Date(trip.createdAt).toLocaleString()}</p>
                  <p className="text-xs text-gray-400 font-mono">
                    Card: {trip.cardUID}
                  </p>
                </div>
                <span className="font-semibold text-primary">
                  ETB {Number(trip.fareAmount).toFixed(2)}
                </span>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};

export default Trips;
