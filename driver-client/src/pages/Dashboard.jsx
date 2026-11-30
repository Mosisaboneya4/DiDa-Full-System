import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { getAssignedRoute, goOnline, goOffline, updateLocation } from '../api/driver';
import { useAuth } from '../context/AuthContext';

const Dashboard = () => {
  const [driver, setDriver] = useState(null);
  const [isOnline, setIsOnline] = useState(false);
  const [loading, setLoading] = useState(true);
  const [statusLoading, setStatusLoading] = useState(false);
  const [locationMessage, setLocationMessage] = useState('');
  const navigate = useNavigate();
  const { user } = useAuth();

  useEffect(() => {
    const fetchRoute = async () => {
      try {
        const response = await getAssignedRoute();
        if (response.success) {
          setDriver(response.data);
          setIsOnline(Boolean(response.data.isOnline));
        }
      } catch (error) {
        console.error('Failed to fetch route:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchRoute();
  }, []);

  useEffect(() => {
    if (!isOnline) return undefined;

    let cancelled = false;

    const sendLocation = () => {
      if (!navigator.geolocation) {
        setLocationMessage('Location is not supported by this browser');
        return;
      }

      navigator.geolocation.getCurrentPosition(
        async (position) => {
          if (cancelled) return;
          try {
            await updateLocation(position.coords.latitude, position.coords.longitude);
            if (!cancelled) {
              setLocationMessage(
                `Location updated at ${new Date().toLocaleTimeString()}`
              );
            }
          } catch (error) {
            if (!cancelled) {
              setLocationMessage('Could not send your location');
            }
          }
        },
        () => {
          if (!cancelled) {
            setLocationMessage('Allow location access so passengers can track the bus');
          }
        },
        { enableHighAccuracy: true, timeout: 10000, maximumAge: 15000 }
      );
    };

    sendLocation();
    const interval = window.setInterval(sendLocation, 30000);

    return () => {
      cancelled = true;
      window.clearInterval(interval);
    };
  }, [isOnline]);

  const handleToggleOnline = async () => {
    setStatusLoading(true);
    try {
      const response = isOnline ? await goOffline() : await goOnline();
      if (response.success) {
        setIsOnline(Boolean(response.data.isOnline));
        setLocationMessage(
          response.data.isOnline
            ? 'You are online. Location sharing will start automatically.'
            : ''
        );
      }
    } catch (error) {
      console.error('Failed to change online status:', error);
      setLocationMessage('Could not change your online status');
    } finally {
      setStatusLoading(false);
    }
  };

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  const bus = driver?.assignedBusId;
  const route = bus?.assignedRouteId;

  return (
    <div className="p-4">
      <div className="flex justify-between items-center mb-6">
        <h2 className="text-2xl font-bold text-gray-800">Dashboard</h2>
        <button
          onClick={() => {
            localStorage.removeItem('token');
            localStorage.removeItem('user');
            window.location.href = '/login';
          }}
          className="text-red-600 text-sm font-semibold"
        >
          Logout
        </button>
      </div>

      <div className="mb-6 flex items-center justify-between gap-4">
        <div>
          <p className="text-gray-600">Welcome, {user?.fullName || 'Driver'}</p>
          <p className={`text-sm font-semibold ${isOnline ? 'text-green-600' : 'text-gray-500'}`}>
            {isOnline ? 'Online and accepting taps' : 'Offline'}
          </p>
        </div>
        <button
          onClick={handleToggleOnline}
          disabled={statusLoading}
          className={`px-4 py-2 rounded-lg font-semibold text-white transition-colors disabled:bg-gray-400 ${
            isOnline ? 'bg-red-600 hover:bg-red-700' : 'bg-primary hover:bg-green-700'
          }`}
        >
          {statusLoading ? 'Please wait...' : isOnline ? 'Go Offline' : 'Go Online'}
        </button>
      </div>

      {route ? (
        <div className="bg-white rounded-lg shadow p-6 mb-6">
          <h3 className="font-semibold text-lg text-gray-800 mb-4">Assigned Route</h3>
          <p className="text-xl font-bold text-primary">{route.routeName}</p>
          <p className="text-gray-600 mt-2">{route.startStop} → {route.endStop}</p>
          <p className="text-gray-600">Fare: ETB {Number(route.fareAmount).toFixed(2)}</p>

          {bus && (
            <div className="mt-4 pt-4 border-t border-gray-200">
              <p className="text-sm text-gray-600">Bus: {bus.plateNumber}</p>
              <p className="text-sm text-gray-600">Capacity: {bus.capacity}</p>
            </div>
          )}

          {locationMessage && (
            <p className="text-xs text-gray-500 mt-4">{locationMessage}</p>
          )}
        </div>
      ) : (
        <div className="bg-yellow-100 border border-yellow-400 text-yellow-700 px-4 py-3 rounded mb-6">
          No bus or route assigned. Please contact your operator.
        </div>
      )}

      <div className="grid grid-cols-2 gap-4">
        <button
          onClick={() => navigate('/verify-card')}
          className="bg-primary text-white p-6 rounded-lg shadow hover:bg-green-700 transition-colors"
        >
          <div className="text-3xl mb-2">💳</div>
          <p className="font-semibold">Verify Card</p>
          <p className="text-sm opacity-90">Tap to process fare</p>
        </button>

        <button
          onClick={() => navigate('/trips')}
          className="bg-white p-6 rounded-lg shadow hover:shadow-md transition-shadow"
        >
          <div className="text-3xl mb-2">📊</div>
          <p className="font-semibold text-gray-800">Trip Summary</p>
          <p className="text-sm text-gray-500">Today's completed taps</p>
        </button>
      </div>
    </div>
  );
};

export default Dashboard;
