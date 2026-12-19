const mongoose = require('mongoose');

// A device that can receive passenger notifications. `token` is the device
// install id today and can hold an FCM registration token when a push provider
// is configured. Notifications themselves are always stored on the server, so
// an offline device still receives them on its next sync.
const deviceSchema = new mongoose.Schema({
  userId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  token: {
    type: String,
    required: true,
    trim: true
  },
  platform: {
    type: String,
    enum: ['android', 'ios', 'web', 'unknown'],
    default: 'unknown'
  },
  notificationsEnabled: {
    type: Boolean,
    default: true
  },
  lastSeenAt: {
    type: Date,
    default: Date.now
  }
}, {
  timestamps: true
});

deviceSchema.index({ userId: 1, token: 1 }, { unique: true });
deviceSchema.index({ token: 1 });

module.exports = mongoose.model('Device', deviceSchema);
