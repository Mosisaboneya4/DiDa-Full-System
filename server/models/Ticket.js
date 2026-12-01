const mongoose = require('mongoose');

const ticketSchema = new mongoose.Schema({
  passengerId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  driverId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Driver',
    required: true
  },
  busId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Bus',
    required: true
  },
  routeId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Route',
    required: true
  },
  cardUID: {
    type: String,
    default: null
  },
  phonePayToken: {
    type: String,
    default: null
  },
  paymentMethod: {
    type: String,
    enum: ['card', 'phone'],
    default: 'card'
  },
  fareAmount: {
    type: Number,
    required: true
  },
  status: {
    type: String,
    enum: ['Completed', 'Failed'],
    default: 'Completed'
  }
}, {
  timestamps: true
});

ticketSchema.index({ cardUID: 1, busId: 1, status: 1, createdAt: -1 });
ticketSchema.index({ phonePayToken: 1, status: 1, createdAt: -1 });
ticketSchema.index({ driverId: 1, createdAt: -1 });
ticketSchema.index({ status: 1, createdAt: -1 });

module.exports = mongoose.model('Ticket', ticketSchema);
