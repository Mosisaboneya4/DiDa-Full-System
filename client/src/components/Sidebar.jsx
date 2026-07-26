import React from 'react';
import { Link, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

const Sidebar = () => {
  const { user } = useAuth();
  const location = useLocation();

  const adminLinks = [
    { path: '/admin', label: 'Dashboard' },
    { path: '/admin/users', label: 'Manage User Accounts' },
    { path: '/admin/config', label: 'System Configuration' },
    { path: '/admin/profile', label: 'Profile/Settings' },
  ];

  const operatorLinks = [
    { path: '/operator', label: 'Dashboard' },
    { path: '/operator/buses', label: 'Buses' },
    { path: '/operator/drivers', label: 'Drivers' },
    { path: '/operator/assign-driver', label: 'Assign Driver to Bus' },
    { path: '/operator/revenue', label: 'Revenue Report' },
    { path: '/operator/complaints', label: 'Complaints' },
    { path: '/operator/profile', label: 'Profile/Settings' },
  ];

  const authorityLinks = [
    { path: '/authority', label: 'Dashboard' },
    { path: '/authority/routes', label: 'Routes' },
    { path: '/authority/fares', label: 'Fare Management' },
    { path: '/authority/buses', label: 'Register Buses' },
    { path: '/authority/reports', label: 'Audit Reports' },
    { path: '/authority/profile', label: 'Profile/Settings' },
  ];

  const links = user?.role === 'admin' ? adminLinks 
    : user?.role === 'bus_operator' ? operatorLinks 
    : authorityLinks;

  const getRoleLabel = (role) => {
    switch (role) {
      case 'admin': return 'Admin';
      case 'bus_operator': return 'Bus Operator';
      case 'transport_authority': return 'Transport Authority';
      default: return role;
    }
  };

  return (
    <div className="w-64 bg-primary min-h-screen text-white flex flex-col">
      <div className="p-6 border-b border-green-700">
        <h1 className="text-xl font-bold">DiDa Transit Admin</h1>
        <p className="text-sm text-green-200 mt-1">{getRoleLabel(user?.role)}</p>
      </div>
      <nav className="flex-1 p-4">
        <ul className="space-y-2">
          {links.map((link) => (
            <li key={link.path}>
              <Link
                to={link.path}
                className={`block px-4 py-2 rounded-lg transition-colors ${
                  location.pathname === link.path
                    ? 'bg-green-700 text-white'
                    : 'text-green-100 hover:bg-green-700'
                }`}
              >
                {link.label}
              </Link>
            </li>
          ))}
        </ul>
      </nav>
      <div className="p-4 border-t border-green-700">
        <Link
          to="/login"
          onClick={() => {
            localStorage.removeItem('token');
            localStorage.removeItem('user');
            window.location.href = '/login';
          }}
          className="block px-4 py-2 rounded-lg text-green-100 hover:bg-green-700 transition-colors"
        >
          Logout
        </Link>
      </div>
    </div>
  );
};

export default Sidebar;
