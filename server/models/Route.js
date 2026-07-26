const mongoose = require('mongoose');

const routeSchema = new mongoose.Schema({
  routeName: {
    type: String,
    required: true,
    unique: true
  },
  startStop: {
    type: String,
    required: true
  },
  endStop: {
    type: String,
    required: true
  },
  stops: [{
    type: String
  }],
  fareAmount: {
    type: Number,
    required: true
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Route', routeSchema);
