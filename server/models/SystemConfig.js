const mongoose = require('mongoose');

const systemConfigSchema = new mongoose.Schema({
  key: {
    type: String,
    unique: true,
    default: 'global'
  },
  systemName: {
    type: String,
    default: 'DiDa Transit'
  },
  version: {
    type: String,
    default: '1.0.0'
  },
  maintenanceMode: {
    type: Boolean,
    default: false
  },
  maxUsers: {
    type: Number,
    default: 1000
  },
  duplicateTapCooldownMinutes: {
    type: Number,
    default: 2,
    min: 0
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('SystemConfig', systemConfigSchema);
