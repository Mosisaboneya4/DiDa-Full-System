import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { getNotifications, markNotificationsRead } from '../api/notifications';

const Notifications = () => {
  const [notifications, setNotifications] = useState([]);
  const [unreadCount, setUnreadCount] = useState(0);
  const [loading, setLoading] = useState(true);
  const [marking, setMarking] = useState(false);

  const fetchNotifications = async () => {
    try {
      const response = await getNotifications();
      if (response.success) {
        setNotifications(response.data);
        setUnreadCount(response.unreadCount || 0);
      }
    } catch (error) {
      console.error('Failed to fetch notifications:', error);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchNotifications();
  }, []);

  const handleMarkRead = async () => {
    setMarking(true);
    try {
      await markNotificationsRead();
      setNotifications((current) => current.map((item) => ({ ...item, isRead: true })));
      setUnreadCount(0);
    } catch (error) {
      console.error('Failed to mark notifications read:', error);
    } finally {
      setMarking(false);
    }
  };

  if (loading) {
    return <div className="p-4">Loading...</div>;
  }

  return (
    <div className="p-4">
      <div className="flex justify-between items-center mb-6">
        <div>
          <h2 className="text-2xl font-bold text-gray-800">Notifications</h2>
          <p className="text-sm text-gray-500">{unreadCount} unread</p>
        </div>
        <button
          onClick={handleMarkRead}
          disabled={marking || unreadCount === 0}
          className="text-primary text-sm font-semibold hover:underline disabled:text-gray-400"
        >
          Mark all read
        </button>
      </div>

      {notifications.length === 0 ? (
        <div className="text-center py-12 bg-white rounded-lg shadow">
          <p className="text-gray-500">No notifications yet</p>
          <p className="text-sm text-gray-400 mt-2">
            Fare updates appear here after a card tap.
          </p>
        </div>
      ) : (
        <div className="space-y-3">
          {notifications.map((notification) => (
            <div
              key={notification._id}
              className={`bg-white rounded-lg shadow p-4 border-l-4 ${
                notification.isRead ? 'border-gray-200' : 'border-primary'
              }`}
            >
              <div className="flex justify-between items-start gap-3">
                <div>
                  <h3 className="font-semibold text-gray-800">{notification.title}</h3>
                  <p className="text-sm text-gray-600 mt-1">{notification.message}</p>
                  <p className="text-xs text-gray-400 mt-2">
                    {new Date(notification.createdAt).toLocaleString()}
                  </p>
                </div>
                {notification.amount != null && (
                  <span className="text-sm font-semibold text-red-600 whitespace-nowrap">
                    -ETB {Number(notification.amount).toFixed(2)}
                  </span>
                )}
              </div>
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

export default Notifications;
