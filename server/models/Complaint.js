const mongoose = require('mongoose');

const complaintSchema = new mongoose.Schema({
  reporterRole: {
    type: String,
    enum: ['admin', 'bus_operator', 'transport_authority', 'passenger', 'driver'],
    required: true
  },
  reporterId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  description: {
    type: String,
    required: true
  },
  status: {
    type: String,
    enum: ['Pending', 'Solved'],
    default: 'Pending'
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Complaint', complaintSchema);
