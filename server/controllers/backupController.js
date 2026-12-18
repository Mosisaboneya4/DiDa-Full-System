const Backup = require('../models/Backup');
const {
  createBackup,
  findBackupFile,
  openBackupStream,
  deleteBackupFile
} = require('../services/backup');

const listBackups = async (req, res) => {
  try {
    const backups = await Backup.find()
      .sort({ createdAt: -1 })
      .limit(50)
      .populate('createdBy', 'fullName email')
      .lean();

    res.json({
      success: true,
      message: 'Backups retrieved successfully',
      data: backups
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const create = async (req, res) => {
  try {
    const backup = await createBackup(req.user._id);

    res.status(201).json({
      success: true,
      message: 'Backup created successfully',
      data: backup
    });
  } catch (error) {
    res.status(error.statusCode || 500).json({
      success: false,
      message: error.message || 'Could not create the backup',
      data: null
    });
  }
};

const download = async (req, res) => {
  try {
    const backup = await Backup.findById(req.params.id);

    if (!backup) {
      return res.status(404).json({
        success: false,
        message: 'Backup not found'
      });
    }

    const file = await findBackupFile(backup);
    if (!file) {
      return res.status(410).json({
        success: false,
        message: 'The backup file is no longer available. Create a new backup.'
      });
    }

    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.setHeader(
      'Content-Disposition',
      `attachment; filename="${backup.filename}"`
    );
    if (backup.size > 0) {
      res.setHeader('Content-Length', backup.size);
    }

    const stream = openBackupStream(backup);
    stream.once('error', (error) => {
      console.error('Could not stream backup:', error.message);
      if (!res.headersSent) {
        res.status(500).json({
          success: false,
          message: 'Could not read the backup file'
        });
      } else {
        res.destroy(error);
      }
    });
    stream.pipe(res);
  } catch (error) {
    if (error.name === 'CastError') {
      return res.status(400).json({
        success: false,
        message: 'Invalid backup id'
      });
    }

    res.status(500).json({
      success: false,
      message: error.message || 'Could not read the backup file'
    });
  }
};

const remove = async (req, res) => {
  try {
    const backup = await Backup.findById(req.params.id);

    if (!backup) {
      return res.status(404).json({
        success: false,
        message: 'Backup not found'
      });
    }

    try {
      await deleteBackupFile(backup);
    } catch (error) {
      // A missing GridFS file should not block deleting stale metadata.
      if (error.message !== 'File not found') {
        throw error;
      }
    }

    await backup.deleteOne();

    res.json({
      success: true,
      message: 'Backup deleted successfully',
      data: null
    });
  } catch (error) {
    if (error.name === 'CastError') {
      return res.status(400).json({
        success: false,
        message: 'Invalid backup id'
      });
    }

    res.status(500).json({
      success: false,
      message: error.message || 'Could not delete the backup',
      data: null
    });
  }
};

module.exports = {
  listBackups,
  create,
  download,
  remove
};
