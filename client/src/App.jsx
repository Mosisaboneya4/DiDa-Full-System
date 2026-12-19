import React from 'react';
import { BrowserRouter as Router, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import { ThemeProvider } from './context/ThemeContext';
import ProtectedRoute from './components/ProtectedRoute';
import Login from './pages/Login';

// Admin Pages
import AdminDashboard from './pages/admin/Dashboard';
import Users from './pages/admin/Users';
import Config from './pages/admin/Config';
import NfcCards from './pages/admin/NfcCards';
import Backups from './pages/admin/Backups';
import AdminProfile from './pages/admin/Profile';

// Operator Pages
import OperatorDashboard from './pages/operator/Dashboard';
import Buses from './pages/operator/Buses';
import Drivers from './pages/operator/Drivers';
import AssignDriver from './pages/operator/AssignDriver';
import Revenue from './pages/operator/Revenue';
import Performance from './pages/operator/Performance';
import Complaints from './pages/operator/Complaints';
import OperatorProfile from './pages/operator/Profile';

// Authority Pages
import AuthorityDashboard from './pages/authority/Dashboard';
import AuthorityRoutes from './pages/authority/Routes';
import Fares from './pages/authority/Fares';
import AuthorityBuses from './pages/authority/Buses';
import Reports from './pages/authority/Reports';
import AuthorityProfile from './pages/authority/Profile';

function App() {
  return (
    <ThemeProvider>
      <AuthProvider>
        <Router>
          <Routes>
          <Route path="/login" element={<Login />} />
          
          {/* Admin Routes */}
          <Route path="/admin" element={
            <ProtectedRoute allowedRoles={['admin']}>
              <AdminDashboard />
            </ProtectedRoute>
          } />
          <Route path="/admin/users" element={
            <ProtectedRoute allowedRoles={['admin']}>
              <Users />
            </ProtectedRoute>
          } />
          <Route path="/admin/config" element={
            <ProtectedRoute allowedRoles={['admin']}>
              <Config />
            </ProtectedRoute>
          } />
          <Route path="/admin/backups" element={
            <ProtectedRoute allowedRoles={['admin']}>
              <Backups />
            </ProtectedRoute>
          } />
          <Route path="/admin/nfc-cards" element={
            <ProtectedRoute allowedRoles={['admin']}>
              <NfcCards />
            </ProtectedRoute>
          } />
          <Route path="/admin/profile" element={
            <ProtectedRoute allowedRoles={['admin']}>
              <AdminProfile />
            </ProtectedRoute>
          } />
          
          {/* Operator Routes */}
          <Route path="/operator" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <OperatorDashboard />
            </ProtectedRoute>
          } />
          <Route path="/operator/buses" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <Buses />
            </ProtectedRoute>
          } />
          <Route path="/operator/drivers" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <Drivers />
            </ProtectedRoute>
          } />
          <Route path="/operator/performance" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <Performance />
            </ProtectedRoute>
          } />
          <Route path="/operator/assign-driver" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <AssignDriver />
            </ProtectedRoute>
          } />
          <Route path="/operator/revenue" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <Revenue />
            </ProtectedRoute>
          } />
          <Route path="/operator/complaints" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <Complaints />
            </ProtectedRoute>
          } />
          <Route path="/operator/profile" element={
            <ProtectedRoute allowedRoles={['bus_operator']}>
              <OperatorProfile />
            </ProtectedRoute>
          } />
          
          {/* Authority Routes */}
          <Route path="/authority" element={
            <ProtectedRoute allowedRoles={['transport_authority']}>
              <AuthorityDashboard />
            </ProtectedRoute>
          } />
          <Route path="/authority/routes" element={
            <ProtectedRoute allowedRoles={['transport_authority']}>
              <AuthorityRoutes />
            </ProtectedRoute>
          } />
          <Route path="/authority/fares" element={
            <ProtectedRoute allowedRoles={['transport_authority']}>
              <Fares />
            </ProtectedRoute>
          } />
          <Route path="/authority/buses" element={
            <ProtectedRoute allowedRoles={['transport_authority']}>
              <AuthorityBuses />
            </ProtectedRoute>
          } />
          <Route path="/authority/reports" element={
            <ProtectedRoute allowedRoles={['transport_authority']}>
              <Reports />
            </ProtectedRoute>
          } />
          <Route path="/authority/profile" element={
            <ProtectedRoute allowedRoles={['transport_authority']}>
              <AuthorityProfile />
            </ProtectedRoute>
          } />
          
          {/* Default redirect */}
          <Route path="/" element={<Navigate to="/login" replace />} />
          </Routes>
        </Router>
      </AuthProvider>
    </ThemeProvider>
  );
}

export default App;
