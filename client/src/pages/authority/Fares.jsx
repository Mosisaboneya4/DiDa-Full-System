import React, { useEffect, useState } from 'react';
import Sidebar from '../../components/Sidebar';
import Header from '../../components/Header';
import { getRoutes, updateFare } from '../../api/authority';

const Fares = () => {
  const [routes, setRoutes] = useState([]);
  const [loading, setLoading] = useState(true);
  const [updating, setUpdating] = useState(false);

  useEffect(() => {
    const fetchRoutes = async () => {
      try {
        const response = await getRoutes();
        if (response.success) {
          setRoutes(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch routes:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchRoutes();
  }, []);

  const handleFareUpdate = async (routeId, newFare) => {
    setUpdating(true);
    try {
      const response = await updateFare(routeId, parseFloat(newFare));
      if (response.success) {
        setRoutes(routes.map(r => 
          r._id === routeId ? { ...r, fareAmount: parseFloat(newFare) } : r
        ));
        alert('Fare updated successfully');
      }
    } catch (error) {
      console.error('Failed to update fare:', error);
      alert('Failed to update fare');
    } finally {
      setUpdating(false);
    }
  };

  if (loading) {
    return (
      <div className="flex">
        <Sidebar />
        <div className="flex-1">
          <Header />
          <div className="p-6">Loading...</div>
        </div>
      </div>
    );
  }

  return (
    <div className="flex">
      <Sidebar />
      <div className="flex-1 bg-gray-50">
        <Header />
        <div className="p-6">
          <h2 className="text-2xl font-bold text-gray-800 mb-6">Fare Management</h2>
          
          <div className="bg-white rounded-lg shadow-md overflow-hidden">
            <table className="min-w-full">
              <thead className="bg-gray-50">
                <tr>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Route Name</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Current Fare</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">New Fare</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Actions</th>
                </tr>
              </thead>
              <tbody className="bg-white divide-y divide-gray-200">
                {routes.map((route) => (
                  <tr key={route._id}>
                    <td className="px-6 py-4 whitespace-nowrap font-medium">{route.routeName}</td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      ${route.fareAmount.toFixed(2)}
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap">
                      <input
                        type="number"
                        step="0.01"
                        defaultValue={route.fareAmount}
                        id={`fare-${route._id}`}
                        className="w-24 px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                      />
                    </td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm">
                      <button
                        onClick={() => {
                          const newFare = document.getElementById(`fare-${route._id}`).value;
                          handleFareUpdate(route._id, newFare);
                        }}
                        disabled={updating}
                        className="bg-primary text-white px-3 py-1 rounded hover:bg-green-700 transition-colors disabled:bg-gray-400"
                      >
                        Update
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
  );
};

export default Fares;
