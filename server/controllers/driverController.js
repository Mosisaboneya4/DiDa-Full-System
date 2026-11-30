const User = require('../models/User');
const NFCCard = require('../models/NFCCard');
const Wallet = require('../models/Wallet');
const Ticket = require('../models/Ticket');
const Transaction = require('../models/Transaction');
const Notification = require('../models/Notification');
const Driver = require('../models/Driver');
const { getSystemConfig } = require('../services/systemConfig');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');

const JWT_SECRET = process.env.JWT_SECRET;

// Login
exports.login = async (req, res) => {
  try {
    const { email, password } = req.body;

    const user = await User.findOne({ email, role: 'driver' });
    if (!user) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    const isMatch = await bcrypt.compare(password, user.passwordHash);
    if (!isMatch) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    const token = jwt.sign({ userId: user._id, role: user.role }, JWT_SECRET, { expiresIn: '24h' });

    res.json({
      success: true,
      data: {
        token,
        user: {
          id: user._id,
          fullName: user.fullName,
          email: user.email,
          role: user.role
        }
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

const normalizeCardUID = (value) => String(value || '').trim().toUpperCase();

// Verify NFC Card (atomic transaction)
exports.verifyCard = async (req, res) => {
  let session;

  try {
    const cardUID = normalizeCardUID(req.body.cardUID);

    if (!cardUID) {
      return res.json({ valid: false, reason: 'Card not registered' });
    }

    // The route is always derived from the driver's assigned bus. Never trust
    // a client-supplied routeId for fare calculation.
    const driver = await Driver.findOne({ userId: req.user._id }).populate({
      path: 'assignedBusId',
      populate: { path: 'assignedRouteId' }
    });

    if (!driver || !driver.assignedBusId) {
      return res.json({
        valid: false,
        reason: 'Driver is not assigned to a bus'
      });
    }

    const route = driver.assignedBusId.assignedRouteId;
    if (!route) {
      return res.json({
        valid: false,
        reason: 'No route is assigned to this bus'
      });
    }

    // Look up NFC Card
    const card = await NFCCard.findOne({ cardUID, isActive: true });
    if (!card) {
      return res.json({
        valid: false,
        reason: 'Card not registered'
      });
    }

    const config = await getSystemConfig();
    const cooldownMinutes = Number(config.duplicateTapCooldownMinutes ?? 2);

    // Duplicate-tap guard: the same card on the same bus cannot be charged
    // twice inside the configured window. A tap on another bus is a new trip.
    if (cooldownMinutes > 0) {
      const duplicate = await Ticket.findOne({
        cardUID,
        busId: driver.assignedBusId._id,
        status: 'Completed',
        createdAt: {
          $gte: new Date(Date.now() - cooldownMinutes * 60 * 1000)
        }
      });

      if (duplicate) {
        return res.json({ valid: false, reason: 'Already paid' });
      }
    }

    const fareAmount = Number(route.fareAmount);
    const wallet = await Wallet.findOne({ passengerId: card.passengerId });

    if (!wallet || wallet.balance < fareAmount) {
      await Ticket.create({
        passengerId: card.passengerId,
        driverId: driver._id,
        busId: driver.assignedBusId._id,
        routeId: route._id,
        cardUID,
        fareAmount,
        status: 'Failed'
      });

      return res.json({ valid: false, reason: 'Insufficient balance' });
    }

    session = await mongoose.startSession();
    session.startTransaction();

    // Re-read the wallet inside the transaction so concurrent taps cannot
    // spend the same balance twice.
    const walletInSession = await Wallet.findById(wallet._id).session(session);
    if (!walletInSession || walletInSession.balance < fareAmount) {
      await session.abortTransaction();

      await Ticket.create({
        passengerId: card.passengerId,
        driverId: driver._id,
        busId: driver.assignedBusId._id,
        routeId: route._id,
        cardUID,
        fareAmount,
        status: 'Failed'
      });

      return res.json({ valid: false, reason: 'Insufficient balance' });
    }

    const remainingBalance = walletInSession.balance - fareAmount;
    walletInSession.balance = remainingBalance;
    walletInSession.lastUpdated = new Date();
    await walletInSession.save({ session });

    const [ticket] = await Ticket.create([{
      passengerId: card.passengerId,
      driverId: driver._id,
      busId: driver.assignedBusId._id,
      routeId: route._id,
      cardUID,
      fareAmount,
      status: 'Completed'
    }], { session });

    await Transaction.create([{
      walletId: walletInSession._id,
      passengerId: card.passengerId,
      ticketId: ticket._id,
      busId: driver.assignedBusId._id,
      routeId: route._id,
      driverId: driver._id,
      type: 'debit',
      amount: fareAmount,
      description: `Bus fare - ${route.routeName}`
    }], { session });

    await Notification.create([{
      passengerId: card.passengerId,
      title: 'Fare charged',
      message: `Fare of ${fareAmount.toFixed(2)} ETB charged on ${route.routeName}`,
      type: 'fare',
      amount: fareAmount,
      routeId: route._id,
      ticketId: ticket._id
    }], { session });

    await session.commitTransaction();

    const passenger = await User.findById(card.passengerId);

    res.json({
      valid: true,
      passengerName: passenger?.fullName || 'Passenger',
      fareAmount,
      remainingBalance
    });

  } catch (error) {
    if (session?.inTransaction()) {
      await session.abortTransaction();
    }
    res.status(500).json({ success: false, message: error.message });
  } finally {
    if (session) {
      session.endSession();
    }
  }
};

// Go Online
exports.goOnline = async (req, res) => {
  try {
    const driverId = req.user._id;
    const driver = await Driver.findOneAndUpdate(
      { userId: driverId },
      { isOnline: true },
      { new: true }
    );
    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Go Offline
exports.goOffline = async (req, res) => {
  try {
    const driverId = req.user._id;
    const driver = await Driver.findOneAndUpdate(
      { userId: driverId },
      { isOnline: false },
      { new: true }
    );
    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Update Location
exports.updateLocation = async (req, res) => {
  try {
    const latitude = Number(req.body.latitude);
    const longitude = Number(req.body.longitude);

    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      return res.status(400).json({
        success: false,
        message: 'Valid latitude and longitude are required'
      });
    }

    const driver = await Driver.findOneAndUpdate(
      { userId: req.user._id },
      { location: { latitude, longitude }, lastLocationUpdate: new Date() },
      { new: true }
    );

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get today's trip summary for the signed-in driver
exports.getTripSummary = async (req, res) => {
  try {
    const driver = await Driver.findOne({ userId: req.user._id });

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    const startOfToday = new Date();
    startOfToday.setHours(0, 0, 0, 0);

    const endOfToday = new Date(startOfToday);
    endOfToday.setDate(endOfToday.getDate() + 1);

    const tickets = await Ticket.find({
      driverId: driver._id,
      status: 'Completed',
      createdAt: { $gte: startOfToday, $lt: endOfToday }
    })
      .populate('routeId', 'routeName startStop endStop')
      .sort({ createdAt: -1 });

    const totalRevenue = tickets.reduce((sum, ticket) => sum + ticket.fareAmount, 0);

    res.json({
      success: true,
      data: {
        date: startOfToday,
        totalTrips: tickets.length,
        totalRevenue,
        recentTrips: tickets.slice(0, 10)
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get Assigned Route
exports.getAssignedRoute = async (req, res) => {
  try {
    const driverId = req.user._id;
    const driver = await Driver.findOne({ userId: driverId }).populate({
      path: 'assignedBusId',
      populate: { path: 'assignedRouteId' }
    });

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};
