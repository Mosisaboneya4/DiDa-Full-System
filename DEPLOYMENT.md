# DiDa Transit deployment guide

## Recommended production architecture

| Component | Host |
| --- | --- |
| Admin / operator / authority dashboard (`client`) | Vercel |
| Backend API (`server`) | Railway |
| Database | MongoDB Atlas |
| Flutter passenger and driver apps | Play Store / App Store / Firebase App Distribution |

Production URLs:

```text
https://app.yourdomain.com   -> dashboard
https://api.yourdomain.com   -> backend API
```

## 1. Deploy the backend on Railway

1. Push this repository to GitHub.
2. In Railway, create a new project and choose **Deploy from GitHub repo**.
3. Select the repository.
4. Set the service root directory to `server`.
5. Build command: `npm install`
6. Start command: `npm start`
7. Add these service variables:

```env
NODE_ENV=production
MONGODB_URI=mongodb+srv://USERNAME:PASSWORD@CLUSTER.mongodb.net/dida?retryWrites=true&w=majority
JWT_SECRET=a-long-random-production-secret
CLIENT_ORIGINS=https://app.yourdomain.com
# Use Brevo or Resend on hosts that block SMTP ports (Render free services).
BREVO_API_KEY=your-brevo-api-key
EMAIL_FROM="DiDa Transit <your-verified-sender@example.com>"
# Or SMTP on hosts with outbound SMTP ports open:
# SMTP_HOST=smtp.gmail.com
# SMTP_PORT=587
# SMTP_SECURE=false
# SMTP_USER=your-email@gmail.com
# SMTP_PASS=your-gmail-app-password
```

Railway provides `PORT` automatically. The server already reads `process.env.PORT`. Render's free web services block outbound SMTP ports 465 and 587, so SMTP email delivery fails there even with valid Gmail credentials; use a Brevo or Resend HTTPS API key instead.

8. Generate a Railway domain, then optionally attach `api.yourdomain.com`.
9. Verify `https://api.yourdomain.com/` returns the API JSON.
10. Run the seed manually once if needed:

```bash
cd server
npm run seed
```

Do not run `npm run seed` in the start command. The seed script cleans collections.

## 2. Deploy the dashboard on Vercel

1. In Vercel, import the same GitHub repository.
2. Set the root directory to `client`.
3. Framework preset: Vite.
4. Build command: `npm run build`
5. Output directory: `dist`
6. Add the environment variable:

```env
VITE_API_BASE_URL=https://api.yourdomain.com
```

7. Add the SPA rewrite from `client/vercel.json`.
8. Attach `app.yourdomain.com`.

Vite environment variables are build-time values. Redeploy after changing `VITE_API_BASE_URL`.

## 3. MongoDB Atlas

- Create a dedicated database user with read/write access to `dida`.
- Allow connections from Railway. If Railway does not provide a fixed egress IP, use `0.0.0.0/0` with a strong password.
- Never commit the Atlas URI.
- Rotate the database password if it has ever been shared or committed.
- Enable backups.

## 4. CORS

The backend should allow the dashboard origin and native mobile requests, but not every website. Use `CLIENT_ORIGINS` and the CORS callback in `server/server.js`.

Native Flutter requests usually have no `Origin` header, so the backend should allow requests with no origin. Flutter web requests must be added to `CLIENT_ORIGINS`.

## 5. Build the Flutter apps for production

Both Flutter apps read a compile-time `API_URL`:

```bash
flutter build apk --release \
  --dart-define=API_URL=https://api.yourdomain.com
```

```bash
flutter build ipa --release \
  --dart-define=API_URL=https://api.yourdomain.com
```

Use HTTPS for production builds. Android blocks cleartext HTTP by default, and iOS has App Transport Security restrictions.

Mobile binaries are not updated by a GitHub push. Build and distribute a new binary through Firebase App Distribution, Play Store internal testing, TestFlight, or the public stores.

## 6. GitHub workflow

- `main` branch: production deployment.
- Feature branches and pull requests: preview deployments on Vercel.
- Railway: auto-deploy from `main`.
- Flutter: optionally add a GitHub Actions workflow on version tags to run tests, build signed binaries, and upload them to Firebase App Distribution.

Keep signing keys, store credentials, Atlas passwords, and JWT secrets in platform secrets, never in Git.
