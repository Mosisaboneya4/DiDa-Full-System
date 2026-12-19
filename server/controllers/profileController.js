const User = require('../models/User');
const Driver = require('../models/Driver');

const toProfile = (user) => {
  const profile = user.toObject ? user.toObject() : { ...user };
  const hasPassword = Boolean(profile.passwordHash);
  delete profile.passwordHash;
  profile.hasPassword = hasPassword;
  return profile;
};

// Current signed-in user profile (UC-21)
exports.getProfile = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);

    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    res.json({ success: true, data: toProfile(user) });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Update name, email, and phone for the signed-in user (UC-21). Every console
// and driver role uses the same validation rules.
exports.updateProfile = async (req, res) => {
  try {
    const { fullName, email, phone } = req.body;
    const updateData = {};

    if (fullName !== undefined) {
      const value = String(fullName).trim();
      if (!value) {
        return res.status(400).json({
          success: false,
          message: 'Full name cannot be empty'
        });
      }
      updateData.fullName = value;
    }

    if (email !== undefined) {
      const value = String(email).trim().toLowerCase();
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) {
        return res.status(400).json({
          success: false,
          message: 'Enter a valid email address'
        });
      }
      const existing = await User.findOne({
        email: value,
        _id: { $ne: req.user._id }
      });
      if (existing) {
        return res.status(400).json({
          success: false,
          message: 'Email already registered'
        });
      }
      updateData.email = value;
    }

    if (phone !== undefined) {
      updateData.phone = String(phone).trim();
    }

    if (Object.keys(updateData).length === 0) {
      return res.status(400).json({
        success: false,
        message: 'Provide a name, email, or phone number to update'
      });
    }

    const user = await User.findByIdAndUpdate(req.user._id, updateData, {
      new: true,
      runValidators: true
    }).select('-passwordHash');

    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    // The operator roster and driver app read the name from the Driver
    // collection, so keep the two records in sync.
    if (user.role === 'driver' && updateData.fullName !== undefined) {
      await Driver.updateOne(
        { userId: user._id },
        { $set: { fullName: updateData.fullName } }
      );
    }

    res.json({
      success: true,
      message: 'Profile updated successfully',
      data: toProfile(user)
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};
