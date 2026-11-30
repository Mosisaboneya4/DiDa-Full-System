import React, { useEffect, useState } from 'react';
import { getTripHistory } from '../api/trips';

const maskCardUID = (uid) => {
  if (!uid) return 'Unknown card';
  if (uid.length <= 8) return uid;
  return uid.substring(0, 4) + '****' + uid.substring(uid.length - 4);
};

const Trips = () => {
  const [trips, setTrips] = useState([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchTrips = async () => {
      try {
        const response = await getTripHistory();
        if (response.success) {
          setTrips(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch trips:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchTrips();
  }, []);

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  return (
    <div className="p-4">
      <h2 className="text-2xl font-bold text-gray-800 mb-6">Trip History</h2>

      {trips.length === 0 ? (
        <div className="text-center py-12 bg-white rounded-lg shadow">
          <p className="text-gray-500">No trips yet</p>
          <p className="text-sm text-gray-400 mt-2">Tap your card on a bus to start riding</p>
        </div>
      ) : (
        <div className="space-y-4">
          {trips.map((trip) => (
            <div key={trip._id} className="bg-white rounded-lg shadow p-4">
              <div className="flex justify-between items-start">
                <div>
                  <h3 className="font-semibold text-gray-800">
                    {trip.routeId?.routeName || 'Unknown Route'}
                  </h3>
                  <p className="text-sm text-gray-500 mt-1">
                    {trip.routeId?.startStop} → {trip.routeId?.endStop}
                  </p>
                  <p className="text-xs text-gray-400 mt-2">
                    {new Date(trip.createdAt).toLocaleString()}
                  </p>
                  <p className="text-xs text-gray-400 font-mono">
                    Card: {maskCardUID(trip.cardUID)}
                  </p>
                  <p className="text-xs text-gray-400">
                    {trip.busId?.plateNumber || 'Bus'} · {trip.driverId?.fullName || 'Driver'}
                  </p>
                </div>
                <div className="text-right">
                  <p className="font-semibold text-primary">
                    ETB {Number(trip.fareAmount).toFixed(2)}
                  </p>
                  <span className={`text-xs px-2 py-1 rounded-full ${
                    trip.status === 'Completed'
                      ? 'bg-green-100 text-green-800'
                      : 'bg-red-100 text-red-800'
                  }`}>
                    {trip.status}
                  </span>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
};

export default Trips;
