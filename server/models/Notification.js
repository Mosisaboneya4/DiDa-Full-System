const mongoose = require('mongoose');

const notificationSchema = new mongoose.Schema({
  passengerId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  title: {
    type: String,
    required: true
  },
  message: {
    type: String,
    required: true
  },
  type: {
    type: String,
    enum: ['fare', 'system', 'complaint'],
    default: 'fare'
  },
  amount: {
    type: Number,
    default: null
  },
  routeId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Route',
    default: null
  },
  ticketId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Ticket',
    default: null
  },
  isRead: {
    type: Boolean,
    default: false
  },
  readAt: {
    type: Date,
    default: null
  },
  // Set when a passenger device acknowledges receipt. A notification created
  // while the device is offline stays null until the next successful sync.
  deliveredAt: {
    type: Date,
    default: null
  },
  pushState: {
    type: String,
    enum: ['queued', 'sent', 'failed'],
    default: 'queued'
  }
}, {
  timestamps: true
});

notificationSchema.index({ passengerId: 1, createdAt: -1 });

module.exports = mongoose.model('Notification', notificationSchema);
