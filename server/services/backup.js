const mongoose = require('mongoose');

const User = require('../models/User');
const Wallet = require('../models/Wallet');
const Transaction = require('../models/Transaction');
const Ticket = require('../models/Ticket');
const Payment = require('../models/Payment');
const Route = require('../models/Route');
const Bus = require('../models/Bus');
const Driver = require('../models/Driver');
const NFCCard = require('../models/NFCCard');
const Notification = require('../models/Notification');
const Complaint = require('../models/Complaint');
const SystemConfig = require('../models/SystemConfig');
const OtpCode = require('../models/OtpCode');
const PhonePayToken = require('../models/PhonePayToken');
const Backup = require('../models/Backup');

const BACKUP_BUCKET = 'backups';
const BACKUP_FORMAT = 'dida-backup-v1';

// Every persisted collection that belongs to the running system. The Backup
// metadata collection is intentionally excluded so a backup never contains
// itself or another backup payload.
const DATA_MODELS = [
  ['users', User],
  ['wallets', Wallet],
  ['transactions', Transaction],
  ['tickets', Ticket],
  ['payments', Payment],
  ['routes', Route],
  ['buses', Bus],
  ['drivers', Driver],
  ['nfcCards', NFCCard],
  ['notifications', Notification],
  ['complaints', Complaint],
  ['systemConfigs', SystemConfig],
  ['otpCodes', OtpCode],
  ['phonePayTokens', PhonePayToken]
];

const getBucket = () => {
  if (!mongoose.connection.db) {
    const error = new Error('Database connection is not ready');
    error.statusCode = 503;
    throw error;
  }

  return new mongoose.mongo.GridFSBucket(mongoose.connection.db, {
    bucketName: BACKUP_BUCKET
  });
};

const buildSnapshot = async () => {
  const collections = {};
  const counts = [];

  for (const [name, model] of DATA_MODELS) {
    const documents = await model.find().lean();
    collections[name] = documents;
    counts.push({ name, count: documents.length });
  }

  return {
    format: BACKUP_FORMAT,
    createdAt: new Date().toISOString(),
    collections,
    counts
  };
};

const uploadBuffer = (bucket, filename, buffer) =>
  new Promise((resolve, reject) => {
    const stream = bucket.openUploadStream(filename, {
      contentType: 'application/json'
    });

    stream.once('error', reject);
    stream.once('finish', () => resolve(stream.id));
    stream.end(buffer);
  });

/**
 * Compiles every data collection into a JSON document and stores it in GridFS.
 * The returned metadata document is what the admin console lists.
 */
const createBackup = async (userId) => {
  const snapshot = await buildSnapshot();
  const buffer = Buffer.from(JSON.stringify(snapshot, null, 2), 'utf8');
  const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
  const filename = `dida-backup-${timestamp}.json`;
  const bucket = getBucket();
  const fileId = await uploadBuffer(bucket, filename, buffer);
  const totalRecords = snapshot.counts.reduce(
    (sum, collection) => sum + collection.count,
    0
  );

  try {
    return await Backup.create({
      filename,
      fileId,
      size: buffer.length,
      totalRecords,
      collections: snapshot.counts,
      createdBy: userId
    });
  } catch (error) {
    // Do not leave an orphaned GridFS file behind when metadata cannot be
    // written.
    await bucket.delete(fileId).catch(() => {});
    throw error;
  }
};

const findBackupFile = async (backup) => {
  const bucket = getBucket();
  return bucket.find({ _id: backup.fileId }).next();
};

const openBackupStream = (backup) => {
  const bucket = getBucket();
  return bucket.openDownloadStream(backup.fileId);
};

const deleteBackupFile = async (backup) => {
  const bucket = getBucket();
  await bucket.delete(backup.fileId);
};

module.exports = {
  BACKUP_FORMAT,
  buildSnapshot,
  createBackup,
  findBackupFile,
  openBackupStream,
  deleteBackupFile
};
