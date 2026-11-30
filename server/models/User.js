const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
  fullName: {
    type: String,
    required: true
  },
  email: {
    type: String,
    required: true,
    unique: true
  },
  passwordHash: {
    type: String,
    required: true
  },
  role: {
    type: String,
    enum: ['admin', 'bus_operator', 'transport_authority', 'passenger', 'driver'],
    required: true
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('User', userSchema);
