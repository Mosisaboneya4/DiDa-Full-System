const Notification = require('../models/Notification');
const Device = require('../models/Device');
const push = require('./push');

// Push the notification to every enabled device of the passenger. If no push
// provider is configured, or the passenger has no registered device, the
// notification stays queued in MongoDB and is delivered when the app syncs.
const deliver = async (notification) => {
  try {
    const devices = await Device.find({
      userId: notification.passengerId,
      notificationsEnabled: true
    }).lean();

    if (devices.length === 0) {
      return;
    }

    const result = await push.sendPush(
      devices.map((device) => device.token),
      {
        title: notification.title,
        body: notification.message,
        data: {
          notificationId: String(notification._id),
          type: notification.type || 'system'
        }
      }
    );

    let pushState = 'failed';
    if (result.sent > 0) {
      pushState = 'sent';
    } else if (result.skipped > 0) {
      pushState = 'queued';
    }

    await Notification.updateOne(
      { _id: notification._id },
      { $set: { pushState } }
    );
  } catch (error) {
    console.error('[notification] Delivery failed:', error.message);
  }
};

// Create a notification. Inside a transaction, pass the session and call
// deliver() yourself after the transaction commits.
const createNotification = async (payload, options = {}) => {
  const [notification] = await Notification.create(
    [payload],
    options.session ? { session: options.session } : undefined
  );

  if (!options.session) {
    deliver(notification);
  }

  return notification;
};

module.exports = { createNotification, deliver };
