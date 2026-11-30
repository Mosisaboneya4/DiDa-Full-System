require('dotenv').config();
const dns = require('dns');
const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const User = require('./models/User');
const Bus = require('./models/Bus');
const Route = require('./models/Route');
const Driver = require('./models/Driver');
const NFCCard = require('./models/NFCCard');
const Wallet = require('./models/Wallet');
const Ticket = require('./models/Ticket');
const Transaction = require('./models/Transaction');
const Complaint = require('./models/Complaint');
const Notification = require('./models/Notification');
const SystemConfig = require('./models/SystemConfig');

const connectDB = async () => {
  try {
    dns.setDefaultResultOrder('ipv4first');
    await mongoose.connect(process.env.MONGODB_URI, {
      family: 4,
      serverSelectionTimeoutMS: 30000
    });
    console.log('MongoDB Connected');
  } catch (error) {
    console.error(`Error: ${error.message}`);
    process.exit(1);
  }
};

const seedData = async () => {
  try {
    await connectDB();

    // Clear existing data
    await User.deleteMany({});
    await Bus.deleteMany({});
    await Route.deleteMany({});
    await Driver.deleteMany({});
    await NFCCard.deleteMany({});
    await Wallet.deleteMany({});
    await Ticket.deleteMany({});
    await Transaction.deleteMany({});
    await Complaint.deleteMany({});
    await Notification.deleteMany({});
    await SystemConfig.deleteMany({});

    await SystemConfig.create({
      key: 'global',
      systemName: 'DiDa Transit',
      version: '1.0.0',
      maintenanceMode: false,
      maxUsers: 1000,
      duplicateTapCooldownMinutes: 2
    });

    console.log('Database cleared');

    // Hash password
    const passwordHash = await bcrypt.hash('password123', 10);

    // Create demo users for every role
    const users = await User.create([
      {
        fullName: 'System Admin',
        email: 'admin@dida.com',
        passwordHash,
        role: 'admin'
      },
      {
        fullName: 'Bus Operator',
        email: 'operator@dida.com',
        passwordHash,
        role: 'bus_operator'
      },
      {
        fullName: 'Transport Authority',
        email: 'authority@dida.com',
        passwordHash,
        role: 'transport_authority'
      },
      {
        fullName: 'Test Passenger',
        email: 'passenger@dida.com',
        passwordHash,
        role: 'passenger'
      },
      {
        fullName: 'John Smith',
        email: 'john.driver@dida.com',
        passwordHash,
        role: 'driver'
      },
      {
        fullName: 'Sarah Johnson',
        email: 'sarah.driver@dida.com',
        passwordHash,
        role: 'driver'
      },
      {
        fullName: 'Mike Williams',
        email: 'mike.driver@dida.com',
        passwordHash,
        role: 'driver'
      }
    ]);

    console.log('Users created');

    // Create wallet for passenger
    const passengerWallet = await Wallet.create({
      passengerId: users[3]._id,
      balance: 50.00
    });

    await Transaction.create({
      walletId: passengerWallet._id,
      passengerId: users[3]._id,
      type: 'credit',
      amount: 50.00,
      description: 'Welcome balance'
    });

    console.log('Passenger wallet created');

    // Create NFC card for passenger
    const nfcCard = await NFCCard.create({
      cardUID: '04:A3:B2:C1:D0:E5:F6',
      passengerId: users[3]._id,
      nickname: 'My Blue Card',
      isActive: true
    });

    console.log('NFC card created');

    // Create routes
    const routes = await Route.create([
      {
        routeName: 'Route 101 - Downtown Express',
        startStop: 'Central Station',
        endStop: 'Airport Terminal',
        stops: ['Central Station', 'City Hall', 'Shopping Mall', 'Business District', 'Airport Terminal'],
        fareAmount: 15.00
      },
      {
        routeName: 'Route 202 - University Line',
        startStop: 'North Campus',
        endStop: 'South Gate',
        stops: ['North Campus', 'Library', 'Student Center', 'Sports Complex', 'South Gate'],
        fareAmount: 12.00
      },
      {
        routeName: 'Route 303 - City Loop',
        startStop: 'Harbor',
        endStop: 'Harbor',
        stops: ['Harbor', 'Old Town', 'Market Square', 'New District', 'Harbor'],
        fareAmount: 10.00
      }
    ]);

    console.log('Routes created');

    // Create drivers
    const drivers = await Driver.create([
      {
        userId: users[4]._id,
        fullName: 'John Smith',
        licenseNumber: 'DL-12345',
        isOnline: false
      },
      {
        userId: users[5]._id,
        fullName: 'Sarah Johnson',
        licenseNumber: 'DL-67890',
        isOnline: false
      },
      {
        userId: users[6]._id,
        fullName: 'Mike Williams',
        licenseNumber: 'DL-54321',
        isOnline: false
      }
    ]);

    console.log('Drivers created');

    // Create buses
    const buses = await Bus.create([
      {
        plateNumber: 'BUS-001',
        capacity: 45,
        status: 'Active',
        assignedDriverId: drivers[0]._id,
        assignedRouteId: routes[0]._id
      },
      {
        plateNumber: 'BUS-002',
        capacity: 50,
        status: 'Active',
        assignedDriverId: drivers[1]._id,
        assignedRouteId: routes[1]._id
      },
      {
        plateNumber: 'BUS-003',
        capacity: 40,
        status: 'Inactive',
        assignedDriverId: null,
        assignedRouteId: null
      },
      {
        plateNumber: 'BUS-004',
        capacity: 55,
        status: 'Active',
        assignedDriverId: drivers[2]._id,
        assignedRouteId: routes[2]._id
      }
    ]);

    console.log('Buses created');

    // Update drivers with assigned bus IDs
    await Driver.findByIdAndUpdate(drivers[0]._id, { assignedBusId: buses[0]._id });
    await Driver.findByIdAndUpdate(drivers[1]._id, { assignedBusId: buses[1]._id });
    await Driver.findByIdAndUpdate(drivers[2]._id, { assignedBusId: buses[3]._id });

    console.log('Drivers updated with bus assignments');

    console.log('\n=== Seed Data Successfully Created ===');
    console.log('\nLogin Credentials:');
    console.log('Admin: admin@dida.com / password123');
    console.log('Operator: operator@dida.com / password123');
    console.log('Authority: authority@dida.com / password123');
    console.log('Passenger: passenger@dida.com / password123');
    console.log('Driver: john.driver@dida.com / password123 (Route 101, 15.00 ETB)');
    console.log('\nTest NFC Card UID: 04:A3:B2:C1:D0:E5:F6');

    process.exit();
  } catch (error) {
    console.error(`Error seeding data: ${error.message}`);
    process.exit(1);
  }
};

seedData();
