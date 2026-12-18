const mongoose = require('mongoose');

const collectionCountSchema = new mongoose.Schema(
  {
    name: {
      type: String,
      required: true
    },
    count: {
      type: Number,
      default: 0
    }
  },
  { _id: false }
);

const backupSchema = new mongoose.Schema(
  {
    filename: {
      type: String,
      required: true
    },
    // GridFS file id. The JSON payload lives in the `backups` bucket so it
    // survives server restarts on hosts with an ephemeral filesystem.
    fileId: {
      type: mongoose.Schema.Types.ObjectId,
      required: true,
      unique: true
    },
    size: {
      type: Number,
      default: 0
    },
    totalRecords: {
      type: Number,
      default: 0
    },
    collections: {
      type: [collectionCountSchema],
      default: []
    },
    createdBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true
    }
  },
  { timestamps: true }
);

backupSchema.index({ createdAt: -1 });

module.exports = mongoose.model('Backup', backupSchema);
