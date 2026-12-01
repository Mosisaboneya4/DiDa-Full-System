const mongoose = require('mongoose');

const phonePayTokenSchema = new mongoose.Schema({
  token: {
    type: String,
    required: true,
    unique: true
  },
  passengerId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  expiresAt: {
    type: Date,
    required: true
  },
  usedAt: {
    type: Date,
    default: null
  },
  usedByDriverId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Driver',
    default: null
  },
  usedBusId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Bus',
    default: null
  },
  // Keep expired tokens briefly so the API can distinguish "expired" from
  // "not found". MongoDB removes the document after this date.
  deleteAt: {
    type: Date,
    required: true
  }
}, {
  timestamps: true
});

phonePayTokenSchema.index({ deleteAt: 1 }, { expireAfterSeconds: 0 });
phonePayTokenSchema.index({ passengerId: 1, createdAt: -1 });

module.exports = mongoose.model('PhonePayToken', phonePayTokenSchema);
