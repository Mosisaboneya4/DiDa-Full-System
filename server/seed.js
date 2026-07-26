require('dotenv').config();
const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const User = require('./models/User');
const Bus = require('./models/Bus');
const Route = require('./models/Route');
const Driver = require('./models/Driver');

const connectDB = async () => {
  try {
    await mongoose.connect(process.env.MONGODB_URI);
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

    console.log('Database cleared');

    // Hash password
    const passwordHash = await bcrypt.hash('password123', 10);

    // Create users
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
      }
    ]);

    console.log('Users created');

    // Create routes
    const routes = await Route.create([
      {
        routeName: 'Route 101 - Downtown Express',
        startStop: 'Central Station',
        endStop: 'Airport Terminal',
        stops: ['Central Station', 'City Hall', 'Shopping Mall', 'Business District', 'Airport Terminal'],
        fareAmount: 2.50
      },
      {
        routeName: 'Route 202 - University Line',
        startStop: 'North Campus',
        endStop: 'South Gate',
        stops: ['North Campus', 'Library', 'Student Center', 'Sports Complex', 'South Gate'],
        fareAmount: 1.75
      },
      {
        routeName: 'Route 303 - City Loop',
        startStop: 'Harbor',
        endStop: 'Harbor',
        stops: ['Harbor', 'Old Town', 'Market Square', 'New District', 'Harbor'],
        fareAmount: 2.00
      }
    ]);

    console.log('Routes created');

    // Create drivers
    const drivers = await Driver.create([
      {
        fullName: 'John Smith',
        licenseNumber: 'DL-12345',
        isOnline: true
      },
      {
        fullName: 'Sarah Johnson',
        licenseNumber: 'DL-67890',
        isOnline: false
      },
      {
        fullName: 'Mike Williams',
        licenseNumber: 'DL-54321',
        isOnline: true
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

    process.exit();
  } catch (error) {
    console.error(`Error seeding data: ${error.message}`);
    process.exit(1);
  }
};

seedData();
