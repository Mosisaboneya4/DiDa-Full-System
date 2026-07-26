import React, { useEffect, useState } from 'react';
import Sidebar from '../../components/Sidebar';
import Header from '../../components/Header';
import { getRoutes, createRoute, updateRoute, deleteRoute } from '../../api/authority';

const Routes = () => {
  const [routes, setRoutes] = useState([]);
  const [loading, setLoading] = useState(true);
  const [showModal, setShowModal] = useState(false);
  const [editingRoute, setEditingRoute] = useState(null);
  const [formData, setFormData] = useState({
    routeName: '',
    startStop: '',
    endStop: '',
    stops: '',
    fareAmount: ''
  });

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

  const handleSubmit = async (e) => {
    e.preventDefault();
    const stopsArray = formData.stops.split(',').map(s => s.trim()).filter(s => s);
    const routeData = {
      ...formData,
      stops: stopsArray,
      fareAmount: parseFloat(formData.fareAmount)
    };

    try {
      let response;
      if (editingRoute) {
        response = await updateRoute(editingRoute._id, routeData);
      } else {
        response = await createRoute(routeData);
      }

      if (response.success) {
        setShowModal(false);
        setEditingRoute(null);
        setFormData({ routeName: '', startStop: '', endStop: '', stops: '', fareAmount: '' });
        const routesRes = await getRoutes();
        if (routesRes.success) setRoutes(routesRes.data);
      }
    } catch (error) {
      console.error('Failed to save route:', error);
      alert('Failed to save route');
    }
  };

  const handleEdit = (route) => {
    setEditingRoute(route);
    setFormData({
      routeName: route.routeName,
      startStop: route.startStop,
      endStop: route.endStop,
      stops: route.stops.join(', '),
      fareAmount: route.fareAmount
    });
    setShowModal(true);
  };

  const handleDelete = async (id) => {
    if (!window.confirm('Are you sure you want to delete this route?')) return;

    try {
      const response = await deleteRoute(id);
      if (response.success) {
        setRoutes(routes.filter(r => r._id !== id));
      }
    } catch (error) {
      console.error('Failed to delete route:', error);
      alert('Failed to delete route');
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
          <div className="flex justify-between items-center mb-6">
            <h2 className="text-2xl font-bold text-gray-800">Routes</h2>
            <button
              onClick={() => {
                setEditingRoute(null);
                setFormData({ routeName: '', startStop: '', endStop: '', stops: '', fareAmount: '' });
                setShowModal(true);
              }}
              className="bg-primary text-white px-4 py-2 rounded-lg hover:bg-green-700 transition-colors"
            >
              Add Route
            </button>
          </div>
          
          <div className="bg-white rounded-lg shadow-md overflow-hidden">
            <table className="min-w-full">
              <thead className="bg-gray-50">
                <tr>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Route Name</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Start</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">End</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Fare</th>
                  <th className="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Actions</th>
                </tr>
              </thead>
              <tbody className="bg-white divide-y divide-gray-200">
                {routes.map((route) => (
                  <tr key={route._id}>
                    <td className="px-6 py-4 whitespace-nowrap font-medium">{route.routeName}</td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">{route.startStop}</td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">{route.endStop}</td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm text-gray-500">${route.fareAmount.toFixed(2)}</td>
                    <td className="px-6 py-4 whitespace-nowrap text-sm">
                      <button
                        onClick={() => handleEdit(route)}
                        className="text-primary hover:text-green-700 font-medium mr-4"
                      >
                        Edit
                      </button>
                      <button
                        onClick={() => handleDelete(route._id)}
                        className="text-red-600 hover:text-red-800 font-medium"
                      >
                        Delete
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          {showModal && (
            <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center">
              <div className="bg-white rounded-lg p-6 w-full max-w-md">
                <h3 className="text-xl font-bold mb-4">{editingRoute ? 'Edit Route' : 'Add Route'}</h3>
                <form onSubmit={handleSubmit}>
                  <div className="space-y-4">
                    <div>
                      <label className="block text-sm font-medium text-gray-700 mb-2">Route Name</label>
                      <input
                        type="text"
                        value={formData.routeName}
                        onChange={(e) => setFormData({ ...formData, routeName: e.target.value })}
                        className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                        required
                      />
                    </div>
                    <div>
                      <label className="block text-sm font-medium text-gray-700 mb-2">Start Stop</label>
                      <input
                        type="text"
                        value={formData.startStop}
                        onChange={(e) => setFormData({ ...formData, startStop: e.target.value })}
                        className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                        required
                      />
                    </div>
                    <div>
                      <label className="block text-sm font-medium text-gray-700 mb-2">End Stop</label>
                      <input
                        type="text"
                        value={formData.endStop}
                        onChange={(e) => setFormData({ ...formData, endStop: e.target.value })}
                        className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                        required
                      />
                    </div>
                    <div>
                      <label className="block text-sm font-medium text-gray-700 mb-2">Stops (comma-separated)</label>
                      <input
                        type="text"
                        value={formData.stops}
                        onChange={(e) => setFormData({ ...formData, stops: e.target.value })}
                        className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                        required
                      />
                    </div>
                    <div>
                      <label className="block text-sm font-medium text-gray-700 mb-2">Fare Amount</label>
                      <input
                        type="number"
                        step="0.01"
                        value={formData.fareAmount}
                        onChange={(e) => setFormData({ ...formData, fareAmount: e.target.value })}
                        className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                        required
                      />
                    </div>
                  </div>
                  <div className="flex justify-end space-x-4 mt-6">
                    <button
                      type="button"
                      onClick={() => setShowModal(false)}
                      className="px-4 py-2 border border-gray-300 rounded-lg hover:bg-gray-50"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      className="bg-primary text-white px-4 py-2 rounded-lg hover:bg-green-700 transition-colors"
                    >
                      {editingRoute ? 'Update' : 'Create'}
                    </button>
                  </div>
                </form>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
};

export default Routes;
