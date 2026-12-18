import { useEffect, useState } from 'react';
import { getRoutes } from '../api/routes';

const Routes = () => {
  const [routes, setRoutes] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const loadRoutes = async () => {
    setLoading(true);
    setError('');
    try {
      const response = await getRoutes();
      if (response.success) {
        setRoutes(response.data || []);
      }
    } catch (requestError) {
      console.error('Failed to fetch routes:', requestError);
      setError('Could not load routes. Please try again.');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadRoutes();
  }, []);

  if (loading) {
    return <div className="p-4">Loading routes...</div>;
  }

  return (
    <div className="p-4">
      <h2 className="text-2xl font-bold text-gray-800 mb-2">Bus Routes</h2>
      <p className="text-sm text-gray-500 mb-6">
        Available routes and fares on DiDa Transit
      </p>

      {error ? (
        <div className="text-center py-12 bg-white rounded-lg shadow">
          <p className="text-red-600 mb-3">{error}</p>
          <button
            onClick={loadRoutes}
            className="text-primary font-semibold hover:underline"
          >
            Try again
          </button>
        </div>
      ) : routes.length === 0 ? (
        <div className="text-center py-12 bg-white rounded-lg shadow">
          <p className="text-gray-500">No routes available at this time.</p>
        </div>
      ) : (
        <div className="space-y-4">
          {routes.map((route) => {
            const stops = Array.isArray(route.stops) ? route.stops : [];

            return (
              <div key={route._id} className="bg-white rounded-lg shadow p-4">
                <div className="flex justify-between items-start gap-3">
                  <div className="min-w-0">
                    <h3 className="font-semibold text-gray-800">
                      {route.routeName}
                    </h3>
                    <p className="text-sm text-gray-500 mt-1">
                      {route.startStop} → {route.endStop}
                    </p>
                  </div>
                  <div className="text-right shrink-0">
                    <p className="text-xs text-gray-400">Fare</p>
                    <p className="font-semibold text-primary">
                      ETB {Number(route.fareAmount || 0).toFixed(2)}
                    </p>
                  </div>
                </div>

                {stops.length > 0 && (
                  <div className="mt-3 border-t border-gray-100 pt-3">
                    <p className="text-xs font-medium text-gray-500 mb-1">
                      Stops
                    </p>
                    <p className="text-xs text-gray-400">
                      {stops.join(' • ')}
                    </p>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};

export default Routes;
