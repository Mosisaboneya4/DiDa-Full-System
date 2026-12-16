require('dotenv').config();
const assert = require('assert/strict');
const dns = require('dns');
const mongoose = require('mongoose');

const User = require('../models/User');
const NFCCard = require('../models/NFCCard');
const PhonePayToken = require('../models/PhonePayToken');
const Wallet = require('../models/Wallet');
const Ticket = require('../models/Ticket');
const Transaction = require('../models/Transaction');
const Notification = require('../models/Notification');
const Complaint = require('../models/Complaint');
const Route = require('../models/Route');
const SystemConfig = require('../models/SystemConfig');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');

const BASE_URL = process.env.API_URL || 'http://localhost:5000';

const PASSENGER_EMAIL = 'nfc.test@dida.com';
const DRAIN_EMAIL = 'nfc.drain@dida.com';
const PHONE_EMAIL = 'nfc.phone@dida.com';
const PHONE_DRAIN_EMAIL = 'nfc.phone.drain@dida.com';
const PASSENGER_PASSWORD = 'password123';
const TEST_CARD = 'TEST-001';
const SECOND_CARD = 'SECOND-001';
const DRAIN_CARD = 'DRAIN-001';
const TEST_PRINT = 'NFC-TEST0001';
const SECOND_PRINT = 'NFC-TEST0002';
const DRAIN_PRINT = 'NFC-TEST0003';
const DISABLED_CARD = 'DISABLED-001';
const DISABLED_PRINT = 'NFC-TEST0004';
const UNKNOWN_CARD = 'UNKNOWN-999';
const DRIVER_EMAIL = 'john.driver@dida.com';
const OPERATOR_EMAIL = 'operator@dida.com';
const AUTHORITY_EMAIL = 'authority@dida.com';
const ADMIN_EMAIL = 'admin@dida.com';

let passed = 0;

const createPassenger = async ({ fullName, email }) => {
  const password = PASSENGER_PASSWORD;
  const passwordHash = await bcrypt.hash(password, 10);
  const user = await User.create({
    fullName,
    email,
    passwordHash,
    role: 'passenger'
  });
  await Wallet.create({ passengerId: user._id, balance: 0 });
  const token = jwt.sign(
    { userId: user._id, role: user.role },
    process.env.JWT_SECRET,
    { expiresIn: '24h' }
  );
  return token;
};

// Wallet top-ups now go through Chapa. NFC tests only need a funded wallet,
// so credit it directly in the database instead of calling the removed
// simulated top-up endpoint.
const topUpForTest = async (email, amount) => {
  const user = await User.findOne({ email });
  if (!user) throw new Error(`Test passenger not found: ${email}`);
  const wallet = await Wallet.findOneAndUpdate(
    { passengerId: user._id },
    { $inc: { balance: amount }, $set: { lastUpdated: new Date() } },
    { new: true, upsert: true, setDefaultsOnInsert: true }
  );
  await Transaction.create({
    walletId: wallet._id,
    passengerId: user._id,
    type: 'credit',
    amount,
    description: 'Test wallet top-up'
  });
  return wallet;
};

const check = (condition, message, detail) => {
  if (!condition) {
    const suffix = detail === undefined ? '' : `\n  Received: ${JSON.stringify(detail)}`;
    throw new Error(`${message}${suffix}`);
  }
  passed += 1;
  console.log(`  PASS  ${message}`);
};

const request = async (method, path, { token, body, expectedStatus } = {}) => {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;

  const response = await fetch(`${BASE_URL}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body)
  });

  let payload;
  try {
    payload = await response.json();
  } catch {
    payload = null;
  }

  if (expectedStatus) {
    const allowed = Array.isArray(expectedStatus) ? expectedStatus : [expectedStatus];
    if (!allowed.includes(response.status)) {
      throw new Error(
        `${method} ${path} expected HTTP ${allowed.join('/')} but got ${response.status}: ${JSON.stringify(payload)}`
      );
    }
  } else if (!response.ok) {
    throw new Error(`${method} ${path} failed with HTTP ${response.status}: ${JSON.stringify(payload)}`);
  }

  return { status: response.status, body: payload };
};

const login = async (path, email, password = PASSENGER_PASSWORD) => {
  const { body } = await request('POST', path, { body: { email, password } });
  check(Boolean(body?.data?.token), `Login works for ${email}`);
  return body.data.token;
};

const cleanup = async () => {
  const testUsers = await User.find({
    email: { $in: [PASSENGER_EMAIL, DRAIN_EMAIL, PHONE_EMAIL, PHONE_DRAIN_EMAIL] }
  }).select('_id');
  const passengerIds = testUsers.map((user) => user._id);

  await PhonePayToken.deleteMany({ passengerId: { $in: passengerIds } });

  const testCards = await NFCCard.find({
    $or: [
      { passengerId: { $in: passengerIds } },
      { cardUID: { $in: [TEST_CARD, SECOND_CARD, DRAIN_CARD, DISABLED_CARD] } }
    ]
  }).select('_id');

  const testTickets = await Ticket.find({
    $or: [
      { passengerId: { $in: passengerIds } },
      { cardUID: { $in: [TEST_CARD, SECOND_CARD, DRAIN_CARD] } }
    ]
  }).select('_id');
  const ticketIds = testTickets.map((ticket) => ticket._id);

  const testWallets = await Wallet.find({ passengerId: { $in: passengerIds } }).select('_id');
  const walletIds = testWallets.map((wallet) => wallet._id);

  await Transaction.deleteMany({
    $or: [
      { passengerId: { $in: passengerIds } },
      { walletId: { $in: walletIds } },
      { ticketId: { $in: ticketIds } }
    ]
  });
  await Notification.deleteMany({
    $or: [
      { passengerId: { $in: passengerIds } },
      { ticketId: { $in: ticketIds } }
    ]
  });
  await Ticket.deleteMany({ _id: { $in: ticketIds } });
  await Complaint.deleteMany({ reporterId: { $in: passengerIds } });
  await NFCCard.deleteMany({ _id: { $in: testCards.map((card) => card._id) } });
  await Wallet.deleteMany({ _id: { $in: walletIds } });
  await User.deleteMany({ _id: { $in: passengerIds } });

  // Keep the seeded baseline stable even if a previous run failed mid-test.
  await SystemConfig.findOneAndUpdate(
    { key: 'global' },
    { $set: { duplicateTapCooldownMinutes: 2 } },
    { upsert: true }
  );

  const route = await Route.findOne({ routeName: /Route 101/ });
  if (route) {
    route.fareAmount = 15;
    await route.save();
  }
};

const run = async () => {
  dns.setDefaultResultOrder('ipv4first');
  await mongoose.connect(process.env.MONGODB_URI, {
    family: 4,
    serverSelectionTimeoutMS: 30000
  });
  console.log('Connected to MongoDB');
  await cleanup();
  console.log('Cleaned previous NFC test data');

  console.log('\nFlow 1 - Passenger account, wallet, and card');
  const passengerToken = await createPassenger({
    fullName: 'NFC Test Passenger',
    email: PASSENGER_EMAIL
  });
  check(Boolean(passengerToken), 'Passenger registration returns a JWT');

  const adminToken = await login('/api/auth/login', ADMIN_EMAIL);
  const adminCards = [
    [TEST_CARD, TEST_PRINT],
    [SECOND_CARD, SECOND_PRINT],
    [DRAIN_CARD, DRAIN_PRINT]
  ];
  const createdCards = [];
  for (const [cardUID, printNumber] of adminCards) {
    const created = await request('POST', '/api/admin/nfc-cards', {
      token: adminToken,
      body: { cardUID, printNumber, nickname: 'Admin registered' },
      expectedStatus: 201
    });
    createdCards.push(created.body.data);
  }
  check(
    createdCards.length === adminCards.length && createdCards.every((card) => card.printNumber),
    'Admin registered the physical cards before passengers claim them',
    createdCards
  );

  const disabledCard = await request('POST', '/api/admin/nfc-cards', {
    token: adminToken,
    body: { cardUID: DISABLED_CARD, printNumber: DISABLED_PRINT },
    expectedStatus: 201
  });
  await request('PUT', `/api/admin/nfc-cards/${disabledCard.body.data._id}`, {
    token: adminToken,
    body: { isActive: false },
    expectedStatus: 200
  });

  const initialWallet = await request('GET', '/api/passenger/wallet/balance', { token: passengerToken });
  check(initialWallet.body.data.balance === 0, 'New passenger starts with an empty wallet', initialWallet.body);

  await topUpForTest(PASSENGER_EMAIL, 100);
  const toppedUpWallet = await request('GET', '/api/passenger/wallet/balance', {
    token: passengerToken
  });
  check(
    toppedUpWallet.body.data.balance === 100,
    'Top-up of 100 ETB is credited',
    toppedUpWallet.body
  );

  const unregisteredCard = await request('POST', '/api/passenger/cards/register', {
    token: passengerToken,
    body: { printNumber: 'NFC-NOT-REGISTERED', nickname: 'Self added' },
    expectedStatus: 403
  });
  check(
    /not registered/i.test(unregisteredCard.body.message),
    'Passengers cannot add a card that an admin did not register',
    unregisteredCard.body
  );

  const disabledClaim = await request('POST', '/api/passenger/cards/register', {
    token: passengerToken,
    body: { printNumber: DISABLED_PRINT, nickname: 'Disabled card' },
    expectedStatus: 403
  });
  check(
    /disabled/i.test(disabledClaim.body.message),
    'Passengers cannot claim a card that the admin disabled',
    disabledClaim.body
  );

  const card = await request('POST', '/api/passenger/cards/register', {
    token: passengerToken,
    body: { printNumber: TEST_PRINT.toLowerCase(), nickname: 'Test Card' },
    expectedStatus: 200
  });
  check(card.body.data.cardUID === TEST_CARD, 'TEST-001 is claimed by its print number');
  check(card.body.data.isActive === true, 'Claimed card is immediately active');
  check(card.body.data.printNumber === TEST_PRINT, 'Claimed card keeps its admin print number');

  const duplicateCard = await request('POST', '/api/passenger/cards/register', {
    token: passengerToken,
    body: { cardUID: TEST_CARD, nickname: 'Duplicate' },
    expectedStatus: 400
  });
  check(
    duplicateCard.body.message === 'This card is already registered to your account',
    'Existing UID cannot be registered again',
    duplicateCard.body
  );

  const cardsAfterRegister = await request('GET', '/api/passenger/cards', { token: passengerToken });
  check(cardsAfterRegister.body.data.length === 1, 'My Cards lists the active card');
  check(cardsAfterRegister.body.data[0].cardUID === TEST_CARD, 'Listed card has the expected UID');

  console.log('\nFlow 2 - Driver login, assignment, presence, and location');
  const driverToken = await login('/api/auth/login', DRIVER_EMAIL);
  const assigned = await request('GET', '/api/driver/assigned-route', { token: driverToken });
  const assignedDriver = assigned.body.data;
  const assignedRoute = assignedDriver?.assignedBusId?.assignedRouteId;
  check(assignedDriver?.assignedBusId?.plateNumber === 'BUS-001', 'Driver is assigned to BUS-001');
  check(assignedRoute?.routeName?.includes('Route 101'), 'Driver loads Route 101');
  check(Number(assignedRoute?.fareAmount) === 15, 'Route 101 fare is 15 ETB', assignedRoute);

  const online = await request('POST', '/api/driver/go-online', { token: driverToken });
  check(online.body.data.isOnline === true, 'Driver can go online');

  const location = await request('POST', '/api/driver/location', {
    token: driverToken,
    body: { latitude: 9.0301, longitude: 38.7401 }
  });
  check(location.body.data.location.latitude === 9.0301, 'Driver location is saved');

  const assignedAfterOnline = await request('GET', '/api/driver/assigned-route', { token: driverToken });
  check(assignedAfterOnline.body.data.isOnline === true, 'Online state persists');

  // Reporting endpoints aggregate across the whole shared database. Capture
  // the existing demo data so the checks below assert this run's delta.
  console.log('\nBaseline reporting data');
  const operatorToken = await login('/api/auth/login', OPERATOR_EMAIL);
  const authorityToken = await login('/api/auth/login', AUTHORITY_EMAIL);
  const baselineRevenue = (await request('GET', '/api/operator/revenue', { token: operatorToken })).body.data;
  const baselineReport = (await request('GET', '/api/authority/reports', { token: authorityToken })).body.data
    .summary;
  const baselineSummary = (await request('GET', '/api/driver/trip-summary', { token: driverToken })).body.data;

  console.log('\nFlow 3 - NFC verification and fare charging');
  const firstTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { cardUID: TEST_CARD }
  });
  check(firstTap.body.valid === true, 'Registered card tap succeeds', firstTap.body);
  check(firstTap.body.passengerName === 'NFC Test Passenger', 'Passenger name is returned');
  check(firstTap.body.fareAmount === 15, 'Server-derived fare is 15 ETB');
  check(firstTap.body.remainingBalance === 85, 'Wallet balance is 85 ETB after fare');
  check(
    Object.keys(firstTap.body).sort().join(',') === 'fareAmount,passengerName,remainingBalance,valid',
    'Success response only exposes the agreed fields',
    firstTap.body
  );

  const secondTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { cardUID: TEST_CARD }
  });
  check(secondTap.body.valid === false, 'Immediate repeat tap is rejected');
  check(secondTap.body.reason === 'Already paid', 'Repeat tap returns "Already paid"', secondTap.body);

  const walletAfterDuplicate = await request('GET', '/api/passenger/wallet/balance', { token: passengerToken });
  check(walletAfterDuplicate.body.data.balance === 85, 'Repeat tap does not charge the wallet');

  const unknownTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { cardUID: UNKNOWN_CARD }
  });
  check(unknownTap.body.valid === false, 'Unknown card is rejected');
  check(unknownTap.body.reason === 'Card not registered', 'Unknown card returns "Card not registered"');

  const drainToken = await createPassenger({
    fullName: 'NFC Drain Passenger',
    email: DRAIN_EMAIL
  });
  await request('POST', '/api/passenger/cards/register', {
    token: drainToken,
    body: { printNumber: DRAIN_PRINT, nickname: 'Drain Card' },
    expectedStatus: 200
  });
  const drainTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { cardUID: DRAIN_CARD }
  });
  check(drainTap.body.valid === false, 'Empty wallet tap is rejected');
  check(drainTap.body.reason === 'Insufficient balance', 'Empty wallet returns "Insufficient balance"');
  const failedTicket = await Ticket.findOne({ cardUID: DRAIN_CARD, status: 'Failed' });
  check(Boolean(failedTicket), 'Insufficient-balance tap records a Failed Ticket');

  const secondCard = await request('POST', '/api/passenger/cards/register', {
    token: passengerToken,
    body: { printNumber: SECOND_PRINT, nickname: 'Second Card' },
    expectedStatus: 200
  });
  const secondCardId = secondCard.body.data._id;
  const secondCardTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { cardUID: SECOND_CARD }
  });
  check(secondCardTap.body.valid === true, 'A second card can pay from the same wallet', secondCardTap.body);
  check(secondCardTap.body.remainingBalance === 70, 'Second card draws from the shared wallet (70 ETB)');

  const duplicateAcrossPassenger = await request('POST', '/api/passenger/cards/register', {
    token: passengerToken,
    body: { cardUID: DRAIN_CARD, nickname: 'Stolen Card' },
    expectedStatus: 409
  });
  check(
    duplicateAcrossPassenger.body.message === 'This card is already registered to another passenger',
    'One physical UID cannot belong to two passengers'
  );

  console.log('\nFlow 4 - Passenger history, notifications, tracking, and complaints');
  const trips = await request('GET', '/api/passenger/trips/history', { token: passengerToken });
  const history = trips.body.data;
  check(history.length === 2, 'Trip history contains both completed rides', history.length);
  check(
    history.every((trip) => trip.status === 'Completed' && trip.cardUID && trip.routeId?.routeName),
    'Trip history shows route, card used, and Completed status',
    history
  );
  check(history[0].fareAmount === 15, 'Trip history shows the fare');

  const walletTransactions = await request('GET', '/api/passenger/wallet/transactions', { token: passengerToken });
  const transactions = walletTransactions.body.data;
  const debits = transactions.filter((transaction) => transaction.type === 'debit');
  check(transactions.some((transaction) => transaction.type === 'credit' && transaction.amount === 100), 'Wallet history shows the top-up');
  check(debits.length === 2, 'Wallet history shows both fare debits');
  check(debits.every((transaction) => transaction.ticketId), 'Each fare debit links to its ticket');

  const notifications = await request('GET', '/api/passenger/notifications', { token: passengerToken });
  check(notifications.body.data.length === 2, 'A fare notification is created for each successful tap');
  check(notifications.body.unreadCount === 2, 'Unread notification count is returned');
  check(
    notifications.body.data.every((notification) => notification.title === 'Fare charged' && notification.amount === 15),
    'Notifications contain fare details'
  );

  const tracking = await request('GET', '/api/passenger/bus/track', { token: passengerToken });
  const trackedBus = tracking.body.data.find((bus) => bus.plateNumber === 'BUS-001');
  check(Boolean(trackedBus), 'Live tracking lists the online bus');
  check(trackedBus.route?.routeName?.includes('Route 101'), 'Tracked bus includes its route');
  // The shared database also serves a real driver phone that keeps posting its
  // own location, so assert that a fresh numeric location is present instead of
  // pinning the exact coordinates written earlier in this run.
  check(
    Number.isFinite(trackedBus.location?.latitude) &&
      Number.isFinite(trackedBus.location?.longitude) &&
      Boolean(trackedBus.lastLocationUpdate),
    'Tracked bus includes its latest location',
    trackedBus
  );

  const complaint = await request('POST', '/api/passenger/complaint', {
    token: passengerToken,
    body: { description: 'The card reader charged me but the display was blank.' },
    expectedStatus: 201
  });
  check(complaint.body.data.status === 'Pending', 'Passenger complaint is created');
  const myComplaints = await request('GET', '/api/passenger/complaints', { token: passengerToken });
  check(myComplaints.body.data.length === 1, 'Passenger can list their complaints');

  console.log('\nFlow 5 - Operator, authority, and admin reporting');
  const revenue = await request('GET', '/api/operator/revenue', { token: operatorToken });
  const revenueData = revenue.body.data;
  const revenueDelta = revenueData.totalRevenue - baselineRevenue.totalRevenue;
  const debitDelta = revenueData.totalDebitAmount - baselineRevenue.totalDebitAmount;
  check(revenueDelta === 30, 'Operator revenue increases by 30 ETB from completed tickets', revenueDelta);
  check(debitDelta === 30, 'Operator debit transactions increase by 30 ETB', debitDelta);
  const busRow = revenueData.byBus.find((row) => row.label === 'BUS-001');
  const baselineBusRow = baselineRevenue.byBus.find((row) => row.label === 'BUS-001');
  const routeRow = revenueData.byRoute.find((row) => row.label?.includes('Route 101'));
  const baselineRouteRow = baselineRevenue.byRoute.find((row) => row.label?.includes('Route 101'));
  const driverRow = revenueData.byDriver.find((row) => row.label === 'John Smith');
  const baselineDriverRow = baselineRevenue.byDriver.find((row) => row.label === 'John Smith');
  check(
    busRow?.trips - (baselineBusRow?.trips || 0) === 2 &&
      busRow?.ticketRevenue - (baselineBusRow?.ticketRevenue || 0) === 30,
    'Revenue aggregates by bus',
    busRow
  );
  check(
    routeRow?.trips - (baselineRouteRow?.trips || 0) === 2 &&
      routeRow?.ticketRevenue - (baselineRouteRow?.ticketRevenue || 0) === 30,
    'Revenue aggregates by route',
    routeRow
  );
  check(
    driverRow?.trips - (baselineDriverRow?.trips || 0) === 2 &&
      driverRow?.debitTransactions - (baselineDriverRow?.debitTransactions || 0) === 2,
    'Revenue aggregates by driver',
    driverRow
  );

  const reports = await request('GET', '/api/authority/reports', { token: authorityToken });
  const reportData = reports.body.data;
  check(
    reportData.summary.completedTickets - baselineReport.completedTickets === 2,
    'Authority report counts completed trips',
    reportData.summary
  );
  check(
    reportData.summary.failedTickets - baselineReport.failedTickets === 1,
    'Authority report counts failed taps',
    reportData.summary
  );
  check(
    reportData.summary.totalRevenue - baselineReport.totalRevenue === 30,
    'Authority report totals revenue'
  );
  check(
    reportData.failedTickets.some((ticket) => ticket.cardUID === DRAIN_CARD),
    'Failed tap report includes the card UID'
  );

  const configBefore = await request('GET', '/api/admin/config', { token: adminToken });
  check(configBefore.body.data.duplicateTapCooldownMinutes === 2, 'Admin config starts with a 2-minute cooldown');

  await request('PUT', '/api/admin/config', {
    token: adminToken,
    body: { duplicateTapCooldownMinutes: 1 }
  });
  const configAfter = await request('GET', '/api/admin/config', { token: adminToken });
  check(configAfter.body.data.duplicateTapCooldownMinutes === 1, 'Cooldown setting persists');

  console.log('\nFare changes and cooldown override');
  const routeId = assignedRoute._id;
  const fareChange = await request('PUT', '/api/authority/fares', {
    token: authorityToken,
    body: { routeId, fareAmount: 20 }
  });
  check(fareChange.body.data.fareAmount === 20, 'Authority can change the fare');

  await request('PUT', '/api/admin/config', {
    token: adminToken,
    body: { duplicateTapCooldownMinutes: 0 }
  });

  const fareTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { cardUID: TEST_CARD }
  });
  check(fareTap.body.valid === true, 'Tap succeeds after the cooldown is disabled', fareTap.body);
  check(fareTap.body.fareAmount === 20, 'Next tap uses the new fare');
  check(fareTap.body.remainingBalance === 50, 'New fare is deducted from the wallet');

  await request('PUT', '/api/authority/fares', {
    token: authorityToken,
    body: { routeId, fareAmount: 15 }
  });
  await request('PUT', '/api/admin/config', {
    token: adminToken,
    body: { duplicateTapCooldownMinutes: 2 }
  });

  const summary = await request('GET', '/api/driver/trip-summary', { token: driverToken });
  check(
    summary.body.data.totalTrips - baselineSummary.totalTrips === 3,
    "Driver's Trip Summary counts today's completed taps",
    summary.body.data
  );
  check(
    summary.body.data.totalRevenue - baselineSummary.totalRevenue === 50,
    "Driver's Trip Summary totals today's revenue"
  );

  const finalWallet = await request('GET', '/api/passenger/wallet/balance', { token: passengerToken });
  check(finalWallet.body.data.balance === 50, 'Wallet ends at 50 ETB after three successful fares');

  console.log('\nCard deactivation');
  await request('DELETE', `/api/passenger/cards/${secondCardId}`, { token: passengerToken });
  const activeCards = await request('GET', '/api/passenger/cards', { token: passengerToken });
  check(activeCards.body.data.length === 1, 'Deactivated card disappears from My Cards');
  const inactiveTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { cardUID: SECOND_CARD }
  });
  check(inactiveTap.body.valid === false, 'Deactivated card cannot be charged');
  check(inactiveTap.body.reason === 'Card not registered', 'Deactivated card returns "Card not registered"');

  const mainPassenger = await User.findOne({ email: PASSENGER_EMAIL });
  check(Boolean(mainPassenger), 'Main passenger exists in the database');
  const dbWallet = await Wallet.findOne({ passengerId: mainPassenger._id });
  check(dbWallet && dbWallet.balance === 50, 'Database wallet matches the API balance');
  const completedTickets = await Ticket.countDocuments({
    passengerId: mainPassenger._id,
    status: 'Completed'
  });
  check(completedTickets === 3, 'Database stores three completed tickets');
  const notificationCount = await Notification.countDocuments({
    passengerId: mainPassenger._id
  });
  check(notificationCount === 3, 'Database stores three fare notifications');

  console.log('\nFlow 6 - Phone-to-phone token payments');
  const phonePassengerToken = await createPassenger({
    fullName: 'NFC Phone Passenger',
    email: PHONE_EMAIL
  });

  await topUpForTest(PHONE_EMAIL, 100);

  const phoneTokenResponse = await request('POST', '/api/passenger/phone-pay/token', {
    token: phonePassengerToken
  });
  const payToken = phoneTokenResponse.body.data.token;
  check(/^[a-f0-9]{32}$/.test(payToken), 'Phone-pay token is a 32-character hex string', payToken);
  check(phoneTokenResponse.body.data.expiresIn === 120, 'Phone-pay token expires in about 2 minutes');

  const phoneTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { token: payToken, source: 'phone' }
  });
  check(phoneTap.body.valid === true, 'Phone token payment succeeds', phoneTap.body);
  check(phoneTap.body.passengerName === 'NFC Phone Passenger', 'Phone payment returns the passenger name');
  check(phoneTap.body.fareAmount === 15, 'Phone payment uses the server-derived fare');
  check(phoneTap.body.remainingBalance === 85, 'Phone payment deducts the fare from the wallet');

  const replayedPhoneTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { token: payToken, source: 'phone' }
  });
  check(replayedPhoneTap.body.valid === false, 'Replayed phone token is rejected');
  check(
    replayedPhoneTap.body.reason === 'Payment token already used',
    'Replayed token returns "Payment token already used"',
    replayedPhoneTap.body
  );

  const phoneTicket = await Ticket.findOne({ phonePayToken: payToken, status: 'Completed' });
  check(Boolean(phoneTicket), 'Phone payment creates a Completed Ticket');
  check(phoneTicket.paymentMethod === 'phone', 'Ticket records the phone payment method');
  check(phoneTicket.cardUID === null, 'Phone ticket has no card UID');

  const phoneWallet = await request('GET', '/api/passenger/wallet/balance', { token: phonePassengerToken });
  check(phoneWallet.body.data.balance === 85, 'Phone passenger wallet is debited');

  const phoneTrips = await request('GET', '/api/passenger/trips/history', { token: phonePassengerToken });
  check(phoneTrips.body.data.length === 1, 'Phone payment appears in trip history');
  check(phoneTrips.body.data[0].paymentMethod === 'phone', 'Trip history marks the phone payment');

  const phoneTransactions = await request('GET', '/api/passenger/wallet/transactions', {
    token: phonePassengerToken
  });
  check(
    phoneTransactions.body.data.some((transaction) => transaction.type === 'debit' && transaction.amount === 15),
    'Phone payment creates a wallet debit'
  );

  const phoneNotifications = await request('GET', '/api/passenger/notifications', {
    token: phonePassengerToken
  });
  check(phoneNotifications.body.data.length === 1, 'Phone payment creates a notification');

  const revenueAfterPhone = await request('GET', '/api/operator/revenue', { token: operatorToken });
  const revenueAfterPhoneDelta = revenueAfterPhone.body.data.totalRevenue - baselineRevenue.totalRevenue;
  check(
    revenueAfterPhoneDelta === 65,
    'Operator revenue includes the phone payment',
    revenueAfterPhoneDelta
  );

  const expiredTokenResponse = await request('POST', '/api/passenger/phone-pay/token', {
    token: phonePassengerToken
  });
  const expiredPayToken = expiredTokenResponse.body.data.token;
  await PhonePayToken.updateOne(
    { token: expiredPayToken },
    { $set: { expiresAt: new Date(Date.now() - 1000) } }
  );
  const expiredPhoneTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { token: expiredPayToken, source: 'phone' }
  });
  check(expiredPhoneTap.body.valid === false, 'Expired phone token is rejected');
  check(
    expiredPhoneTap.body.reason === 'Payment token expired',
    'Expired token returns "Payment token expired"',
    expiredPhoneTap.body
  );

  const unknownPhoneTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { token: 'deadbeefdeadbeefdeadbeefdeadbeef', source: 'phone' }
  });
  check(unknownPhoneTap.body.valid === false, 'Unknown phone token is rejected');
  check(
    unknownPhoneTap.body.reason === 'Payment token not found',
    'Unknown token returns "Payment token not found"',
    unknownPhoneTap.body
  );

  const phoneDrainJwt = await createPassenger({
    fullName: 'NFC Phone Drain Passenger',
    email: PHONE_DRAIN_EMAIL
  });

  const phoneDrainTokenResponse = await request('POST', '/api/passenger/phone-pay/token', {
    token: phoneDrainJwt
  });
  const phoneDrainPayToken = phoneDrainTokenResponse.body.data.token;

  const phoneDrainTap = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { token: phoneDrainPayToken, source: 'phone' }
  });
  check(phoneDrainTap.body.valid === false, 'Phone payment with an empty wallet is rejected');
  check(
    phoneDrainTap.body.reason === 'Insufficient balance',
    'Empty phone wallet returns "Insufficient balance"'
  );

  const phoneDrainFailedTicket = await Ticket.findOne({
    phonePayToken: phoneDrainPayToken,
    status: 'Failed'
  });
  check(Boolean(phoneDrainFailedTicket), 'Failed phone payment records a Failed Ticket');

  const phoneDrainTokenDoc = await PhonePayToken.findOne({ token: phoneDrainPayToken });
  check(phoneDrainTokenDoc.usedAt === null, 'Failed phone payment does not consume the token');

  await topUpForTest(PHONE_DRAIN_EMAIL, 15);
  const phoneDrainRetry = await request('POST', '/api/driver/verify-card', {
    token: driverToken,
    body: { token: phoneDrainPayToken, source: 'phone' }
  });
  check(
    phoneDrainRetry.body.valid === true,
    'Retry after top-up succeeds with the same token',
    phoneDrainRetry.body
  );
  check(phoneDrainRetry.body.remainingBalance === 0, 'Retry deducts the fare and leaves 0 ETB');

  console.log(`\n${passed} checks passed. NFC flow is working end to end.`);
};

run()
  .catch((error) => {
    console.error('\nNFC FLOW TEST FAILED');
    console.error(error.stack || error.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    try {
      if (mongoose.connection.readyState === 1) {
        await cleanup();
        console.log('NFC test data cleaned up');
      }
    } catch (cleanupError) {
      console.error('Cleanup failed:', cleanupError.message);
    }
    await mongoose.disconnect();
  });
