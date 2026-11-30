const SystemConfig = require('../models/SystemConfig');

const DEFAULT_CONFIG = {
  key: 'global',
  systemName: 'DiDa Transit',
  version: '1.0.0',
  maintenanceMode: false,
  maxUsers: 1000,
  duplicateTapCooldownMinutes: 2
};

const getSystemConfig = async () => {
  let config = await SystemConfig.findOne({ key: 'global' });

  if (!config) {
    config = await SystemConfig.create(DEFAULT_CONFIG);
  }

  return config;
};

const updateSystemConfig = async (updates) => {
  const allowed = [
    'systemName',
    'version',
    'maintenanceMode',
    'maxUsers',
    'duplicateTapCooldownMinutes'
  ];

  const sanitized = {};
  for (const field of allowed) {
    if (updates[field] !== undefined) {
      sanitized[field] = updates[field];
    }
  }

  if (sanitized.duplicateTapCooldownMinutes !== undefined) {
    const minutes = Number(sanitized.duplicateTapCooldownMinutes);
    if (!Number.isFinite(minutes) || minutes < 0) {
      throw new Error('Duplicate-tap cooldown must be zero or greater');
    }
    sanitized.duplicateTapCooldownMinutes = minutes;
  }

  if (sanitized.maxUsers !== undefined) {
    const maxUsers = Number(sanitized.maxUsers);
    if (!Number.isFinite(maxUsers) || maxUsers < 1) {
      throw new Error('Max users must be at least 1');
    }
    sanitized.maxUsers = maxUsers;
  }

  return SystemConfig.findOneAndUpdate(
    { key: 'global' },
    { $set: sanitized, $setOnInsert: { key: 'global' } },
    { new: true, upsert: true, runValidators: true }
  );
};

module.exports = {
  DEFAULT_CONFIG,
  getSystemConfig,
  updateSystemConfig
};
