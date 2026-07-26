const mongoose = require('mongoose');

const ticketSchema = new mongoose.Schema({
  passengerId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  routeId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Route',
    required: true
  },
  fareAmount: {
    type: Number,
    required: true
  },
  status: {
    type: String,
    enum: ['Valid', 'Used', 'Expired'],
    default: 'Valid'
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Ticket', ticketSchema);
