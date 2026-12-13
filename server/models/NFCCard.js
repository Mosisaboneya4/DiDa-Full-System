const mongoose = require('mongoose');

const nfcCardSchema = new mongoose.Schema({
  cardUID: {
    type: String,
    required: true,
    unique: true,
    trim: true,
    uppercase: true
  },
  passengerId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  },
  printNumber: {
    type: String,
    required: false,
    trim: true
  },
  nickname: {
    type: String,
    default: ''
  },
  isActive: {
    type: Boolean,
    default: true
  },
  disabledByAdmin: {
    type: Boolean,
    default: false
  },
  registeredAt: {
    type: Date,
    default: Date.now
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('NFCCard', nfcCardSchema);
