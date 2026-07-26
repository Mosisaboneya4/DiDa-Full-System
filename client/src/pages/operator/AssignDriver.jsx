import React, { useEffect, useState } from 'react';
import Sidebar from '../../components/Sidebar';
import Header from '../../components/Header';
import { getDrivers, getBuses, assignDriverToBus } from '../../api/operator';

const AssignDriver = () => {
  const [drivers, setDrivers] = useState([]);
  const [buses, setBuses] = useState([]);
  const [selectedDriver, setSelectedDriver] = useState('');
  const [selectedBus, setSelectedBus] = useState('');
  const [loading, setLoading] = useState(true);
  const [assigning, setAssigning] = useState(false);

  useEffect(() => {
    const fetchData = async () => {
      try {
        const [driversRes, busesRes] = await Promise.all([getDrivers(), getBuses()]);
        if (driversRes.success) setDrivers(driversRes.data);
        if (busesRes.success) setBuses(busesRes.data);
      } catch (error) {
        console.error('Failed to fetch data:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchData();
  }, []);

  const handleAssign = async () => {
    if (!selectedDriver || !selectedBus) {
      alert('Please select both a driver and a bus');
      return;
    }

    setAssigning(true);
    try {
      const response = await assignDriverToBus(selectedDriver, selectedBus);
      if (response.success) {
        alert('Driver assigned successfully');
        setSelectedDriver('');
        setSelectedBus('');
      }
    } catch (error) {
      console.error('Failed to assign driver:', error);
      alert('Failed to assign driver');
    } finally {
      setAssigning(false);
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
          <h2 className="text-2xl font-bold text-gray-800 mb-6">Assign Driver to Bus</h2>
          
          <div className="bg-white rounded-lg shadow-md p-6">
            <div className="space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-2">Select Driver</label>
                <select
                  value={selectedDriver}
                  onChange={(e) => setSelectedDriver(e.target.value)}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                >
                  <option value="">Choose a driver...</option>
                  {drivers.map((driver) => (
                    <option key={driver._id} value={driver._id}>
                      {driver.fullName} ({driver.licenseNumber})
                    </option>
                  ))}
                </select>
              </div>
              
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-2">Select Bus</label>
                <select
                  value={selectedBus}
                  onChange={(e) => setSelectedBus(e.target.value)}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
                >
                  <option value="">Choose a bus...</option>
                  {buses.map((bus) => (
                    <option key={bus._id} value={bus._id}>
                      {bus.plateNumber} (Capacity: {bus.capacity})
                    </option>
                  ))}
                </select>
              </div>
              
              <button
                onClick={handleAssign}
                disabled={assigning}
                className="bg-primary text-white px-4 py-2 rounded-lg hover:bg-green-700 transition-colors disabled:bg-gray-400"
              >
                {assigning ? 'Assigning...' : 'Assign Driver'}
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};

export default AssignDriver;
