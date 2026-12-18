# DiDa Transit System

A comprehensive transit management system with NFC card-based fare payment, featuring separate applications for passengers, drivers, bus operators, transport authorities, and system administrators.

## Architecture

The system consists of five separate applications:

1. **Backend API** - Express.js REST API with MongoDB
2. **Admin Client** - React web app for system administrators
3. **Passenger Client** - React web app for passengers
4. **Driver Client** - React web app for bus drivers
5. **Operator/Authority Client** - React web app for bus operators and transport authorities

## NFC-Based Fare Payment Flow

### Overview

The system uses NFC cards for tap-to-pay fare collection. Passengers register their NFC cards through the passenger app, and drivers verify cards at boarding using NFC readers (phone NFC or external USB/OTG readers).

### Key Features

- **Card Registration**: Passengers can register multiple NFC cards to their account
- **Wallet System**: Balance is linked to the passenger account, not individual cards
- **Tap-to-Pay**: Drivers verify cards with a single tap or manual UID entry
- **Atomic Transactions**: Fare deduction is handled atomically on the server
- **Trip History**: Complete record of all completed trips

### Flow

1. **Passenger Setup**
   - Register account via passenger app
   - Add NFC card by tapping or entering UID
   - Top up wallet balance

2. **Boarding Process**
   - Driver opens Verify Card page
   - Passenger taps NFC card to reader (or driver manually enters UID)
   - Backend validates card and checks balance
   - If sufficient: deducts fare, creates transaction and ticket
   - If insufficient: shows error message
   - Driver sees immediate success/failure feedback

3. **Post-Trip**
   - Passenger views trip history in app
   - Driver views trip summary and revenue
   - Admin views overall revenue reports

## Project Structure

```
busdashboard/
├── server/                 # Backend API
│   ├── config/
│   ├── controllers/
│   ├── middleware/
│   ├── models/
│   ├── routes/
│   ├── seed.js
│   └── server.js
├── client/                 # Admin web app
│   ├── src/
│   │   ├── api/
│   │   ├── components/
│   │   ├── context/
│   │   └── pages/
│   └── ...
├── passenger-client/       # Passenger web app
│   ├── src/
│   │   ├── api/
│   │   ├── components/
│   │   ├── context/
│   │   └── pages/
│   └── ...
└── driver-client/          # Driver web app
    ├── src/
    │   ├── api/
    │   ├── components/
    │   ├── context/
    │   └── pages/
    └── ...
```

## Setup Instructions

### Prerequisites

- Node.js (v18 or higher)
- MongoDB Atlas account
- npm or yarn

### Backend Setup

1. Navigate to server directory:
```bash
cd server
```

2. Install dependencies:
```bash
npm install
```

3. Create `.env` file:
```env
MONGODB_URI=mongodb+srv://your-username:your-password@your-cluster.mongodb.net/?appName=DiDaTransit
JWT_SECRET=your-super-secret-jwt-key-change-this-in-production
PORT=5000
# Email OTP delivery: use Brevo or Resend on Render (SMTP ports are blocked there).
BREVO_API_KEY=your-brevo-api-key
EMAIL_FROM="DiDa Transit <your-verified-sender@example.com>"
# Local/paid hosts can use SMTP instead:
# SMTP_HOST=smtp.gmail.com
# SMTP_PORT=587
# SMTP_SECURE=false
# SMTP_USER=your-email@gmail.com
# SMTP_PASS=your-gmail-app-password
# Chapa wallet top-up payments
CHAPA_SECRET_KEY=CHASECK_TEST-your-secret-key
CHAPA_WEBHOOK_SECRET=your-webhook-secret
APP_BASE_URL=https://dida-api.onrender.com
```

4. Seed the database:
```bash
npm run seed
```

5. Start the server:
```bash
npm start
```

### Admin Client Setup

1. Navigate to client directory:
```bash
cd client
```

2. Install dependencies:
```bash
npm install
```

3. Create `.env` file:
```env
VITE_API_BASE_URL=http://localhost:5000
```

4. Start the dev server:
```bash
npm run dev
```

### Passenger Client Setup

1. Navigate to passenger-client directory:
```bash
cd passenger-client
```

2. Install dependencies:
```bash
npm install
```

3. Create `.env` file:
```env
VITE_API_BASE_URL=http://localhost:5000
```

4. Start the dev server:
```bash
npm run dev
```

### Driver Client Setup

1. Navigate to driver-client directory:
```bash
cd driver-client
```

2. Install dependencies:
```bash
npm install
```

3. Create `.env` file:
```env
VITE_API_BASE_URL=http://localhost:5000
```

4. Start the dev server:
```bash
npm run dev
```

## Demo Credentials

### Admin
- Email: admin@dida.com
- Password: password123

### Bus Operator
- Email: operator@dida.com
- Password: password123

### Transport Authority
- Email: authority@dida.com
- Password: password123

### Passenger
- Email: passenger@dida.com
- Password: password123
- **Note**: The passenger app registers new accounts via an email OTP; new seeded passengers use the password shown above.

### Driver
- Email: john.driver@dida.com
- Password: password123
- Additional seeded drivers: sarah.driver@dida.com and mike.driver@dida.com

### Test NFC Card UID
- UID: 04:A3:B2:C1:D0:E5:F6

## API Endpoints

### Authentication
- `POST /api/auth/login` - Admin/Operator/Authority login
- `POST /api/passenger/login` - Passenger login
- `POST /api/passenger/register/request-otp` - Start email OTP registration
- `POST /api/passenger/register/verify-otp` - Verify registration code
- `POST /api/passenger/register/resend-otp` - Resend registration code
- `POST /api/passenger/password/forgot` - Request a password reset code
- `POST /api/passenger/password/verify-otp` - Verify the reset code
- `POST /api/passenger/password/reset` - Set a new password
- `POST /api/passenger/password/resend-otp` - Resend a password reset code
- `POST /api/driver/login` - Driver login

### Passenger Routes
- `POST /api/passenger/cards/register` - Register NFC card
- `GET /api/passenger/cards` - List registered cards
- `DELETE /api/passenger/cards/:id` - Deactivate card
- `GET /api/passenger/wallet/balance` - Get wallet balance
- `GET /api/passenger/wallet/transactions` - Get transaction history
- `GET /api/passenger/trips/history` - Get trip history

### Chapa Payments
- `POST /payments/initialize` - Start a wallet top-up (JWT, passenger role)
- `GET /payments/:tx_ref/status` - Poll and verify a payment (JWT, passenger role)
- `POST /chapa/webhook` - Chapa webhook, verified with `x-chapa-signature`
- `GET /payment-done` - Chapa return page used by the Flutter WebView

### Driver Routes
- `POST /api/driver/verify-card` - Verify NFC card and process fare
- `POST /api/driver/go-online` - Set driver online status
- `POST /api/driver/go-offline` - Set driver offline status
- `POST /api/driver/location` - Update driver location
- `GET /api/driver/trip-summary` - Get trip statistics
- `GET /api/driver/assigned-route` - Get assigned route and bus

### Admin Routes
- `GET /api/admin/dashboard` - Get dashboard statistics
- `GET /api/admin/users` - List all users
- `POST /api/admin/users` - Create a user (roles: admin, bus_operator, transport_authority, driver)
- `PUT /api/admin/users/:id` - Update a user
- `DELETE /api/admin/users/:id` - Delete a user
- `POST /api/admin/config` - Update system configuration

### Operator Routes
- `GET /api/operator/dashboard` - Get operator dashboard
- `GET /api/operator/buses` - List buses
- `GET /api/operator/drivers` - List drivers
- `POST /api/operator/assign-driver` - Assign driver to bus

### Authority Routes
- `GET /api/authority/dashboard` - Get authority dashboard
- `GET /api/authority/routes` - List routes
- `POST /api/authority/routes` - Create route
- `PUT /api/authority/routes/:id` - Update route
- `GET /api/authority/buses` - List buses
- `POST /api/authority/buses` - Register bus
- `PUT /api/authority/buses/:id` - Update bus details, status, or assigned route
- `POST /api/authority/assign-route` - Assign a route to a bus
- `GET /api/authority/fares` - View fares
- `POST /api/authority/fares` - Update fares

## NFC Card Integration

### HID Keyboard Wedge Readers

External USB/OTG NFC readers commonly operate in HID keyboard wedge mode, which automatically types the card UID into the focused input field when a card is tapped. The driver client's Verify Card page is designed to work with this:

- Auto-focused input field always ready for card tap
- Auto-submits on Enter key (triggered by reader)
- Supports manual UID entry for testing
- Immediate visual feedback (success/failure)

### Phone NFC Readers

For future Flutter implementation, the app can use the phone's built-in NFC reader to directly read card UIDs without requiring external hardware.

## Database Models

### User
- fullName
- email
- passwordHash
- role (admin, bus_operator, transport_authority, passenger, driver)

### NFCCard
- cardUID (unique)
- passengerId
- nickname
- isActive
- registeredAt

### Wallet
- passengerId
- balance
- lastUpdated

### Transaction
- walletId
- paymentId (set for Chapa wallet top-ups, unique)
- type (credit/debit)
- amount
- description
- createdAt

### Payment
- tx_ref (unique)
- userId
- amount
- currency
- status (pending/success/failed)
- purpose (wallet_topup)
- checkoutUrl
- chapaReference
- failureReason
- verifiedAt
- creditedAt

### Ticket
- passengerId
- routeId
- cardUID
- fareAmount
- status (Completed, Failed)
- createdAt

### Route
- routeName
- startStop
- endStop
- stops
- fareAmount

### Bus
- plateNumber
- capacity
- status
- assignedDriverId
- assignedRouteId

### Driver
- userId
- fullName
- licenseNumber
- isOnline
- assignedBusId
- assignedRouteId

## Security Features

- JWT-based authentication
- Role-based access control
- Password hashing with bcrypt
- Protected routes with middleware
- Atomic transactions for fare deduction

## Future Enhancements

- Flutter mobile apps for passengers and drivers
- Real-time bus tracking
- Push notifications
- Advanced analytics and reporting
- Multi-language support

## License

MIT
