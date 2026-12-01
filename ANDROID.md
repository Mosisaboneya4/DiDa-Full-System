# Android builds

Both Flutter apps target Android only:

| App | Folder | Application ID | Workflow |
| --- | --- | --- | --- |
| DiDa Passenger | `passenger-phone` | `com.dida.passenger_phone` | `android-passenger.yml` |
| DiDa Driver | `driver-phone` | `com.dida.driver_phone` | `android-driver.yml` |

The workflows live in `.github/workflows/`. They run when:

- You push to `main` and files under the matching app folder change.
- You push a tag such as `passenger-v1.0.0` or `driver-v1.0.0` (this also creates a GitHub Release).
- You start them manually from **Actions → workflow → Run workflow**.

Outputs per run:

- **APK** — `build/app/outputs/flutter-apk/app-release.apk` (sideload, Firebase App Distribution, direct download).
- **AAB** — `build/app/outputs/bundle/release/app-release.aab` (Google Play upload).

---

## One-time signing setup

The release keystores are stored **outside the repository**:

```text
C:\Users\M0SS\.dida-keys\passenger-release.jks
C:\Users\M0SS\.dida-keys\driver-release.jks
```

**Back this folder up somewhere safe.** If you lose a keystore, you cannot publish updates for an app that is already installed or published under that key.

Copy-paste files for the secret values:

```text
C:\Users\M0SS\.dida-keys\secrets\
```

Each file contains only the value, with no name and no trailing newline.

### Add the secrets

GitHub repository → **Settings → Secrets and variables → Actions → New repository secret**.

Add these eight:

| Secret name | Copy from |
| --- | --- |
| `PASSENGER_KEYSTORE_BASE64` | `PASSENGER_KEYSTORE_BASE64.txt` |
| `PASSENGER_KEYSTORE_PASSWORD` | `PASSENGER_KEYSTORE_PASSWORD.txt` |
| `PASSENGER_KEY_ALIAS` | `PASSENGER_KEY_ALIAS.txt` |
| `PASSENGER_KEY_PASSWORD` | `PASSENGER_KEY_PASSWORD.txt` |
| `DRIVER_KEYSTORE_BASE64` | `DRIVER_KEYSTORE_BASE64.txt` |
| `DRIVER_KEYSTORE_PASSWORD` | `DRIVER_KEYSTORE_PASSWORD.txt` |
| `DRIVER_KEY_ALIAS` | `DRIVER_KEY_ALIAS.txt` |
| `DRIVER_KEY_PASSWORD` | `DRIVER_KEY_PASSWORD.txt` |

The first workflow run fails at **Configure signing** until these exist. That is expected. Add the secrets, then re-run the job.

Never commit the keystores, `key.properties`, or the secrets folder. `android/.gitignore` already excludes `key.properties`, `*.jks`, and `*.keystore`.

---

## Build and download

1. Push a change under the app folder, or run the workflow manually.
2. Open **Actions** → the run → **Artifacts**.
3. Download `passenger-apk`, `passenger-aab`, `driver-apk`, or `driver-aab`.

---

## Create a release

Bump the version in the app’s `pubspec.yaml` first:

```yaml
version: 1.0.0+1
```

- `1.0.0` is the version name shown to users.
- `+1` is the build number. It must increase for every Play Store upload.

Then tag and push:

```bash
git tag passenger-v1.0.0
git push origin passenger-v1.0.0
```

```bash
git tag driver-v1.0.0
git push origin driver-v1.0.0
```

The matching workflow builds the APK and AAB and attaches both to a GitHub Release.

---

## API URL

The production API is baked into the app at build time:

```bash
--dart-define=API_URL=https://dida-api.onrender.com
```

If the backend moves to a custom domain, update the URL in both workflow files and rebuild. Installed apps keep calling the old URL until they are updated.

For local development, the defaults still apply:

- Android emulator: `http://10.0.2.2:5000`
- Web: `http://localhost:5000`

Release builds from CI always use the HTTPS production URL.

---

## Local signed release builds

CI injects the keystore from secrets. To build a signed release locally, place the keystore in `android/app/` and create `android/key.properties`:

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=passenger
storeFile=passenger-release.jks
```

Use `driver-release.jks` and `keyAlias=driver` for the driver app.

Both files are gitignored. Without `key.properties`, release builds fall back to debug signing so `flutter run --release` still works.

---

## NFC payments

Both apps declare the `NFC` permission and `android.hardware.nfc` as optional, so the apps still install on phones without NFC and show the manual fallback.

The passenger app also declares an HCE (Host Card Emulation) service in `PhonePayApduService.kt`:

- AID: `F044494441504159` (`DIDAPAY`)
- APDU service config: `android/app/src/main/res/xml/apduservice.xml`
- The Flutter side pushes the short-lived token through the `com.dida.passenger_phone/phone_pay` MethodChannel.
- The driver app selects the same AID over ISO-DEP, reads the token, and sends it to `POST /api/driver/verify-card` with `source: "phone"`.

`minSdk` is 24, which is above the Android 4.4 (API 19) requirement for HCE.

**NFC does not work on emulators.** Use two physical Android phones for the phone-to-phone test, or one phone plus a physical NFC card.

### Physical-device test

Passenger card scan:

1. Install the passenger APK on an NFC phone and sign in as `passenger@dida.com` / `password123`.
2. Open **Cards → Add new card**. The animated scan screen should start automatically.
3. Hold a physical NFC card against the back of the phone. The card should appear in **My Cards** without typing anything.
4. Tap the same card again. The app should show a clear "already registered to your account" message.
5. Register the same UID from another passenger account. The app should show "already registered to another passenger".
6. On a phone without NFC, open **Add new card** and confirm only the manual card-ID form is shown.
7. Turn NFC off and open **Add new card**. The app should show a dialog with **Open settings** and **Enter manually**.

Driver card reader:

1. Install the driver APK on a second NFC phone and sign in as `john.driver@dida.com` / `password123`.
2. Tap **Start card reader**. The screen should show **Waiting for tap...**.
3. Tap a registered passenger card. The full-screen green result should show the passenger name, fare, and remaining balance.
4. Tap the same card again immediately. The red result should say **Already paid**.
5. Tap an unknown card. The red result should say **Card not registered**.
6. Wait about two seconds. The reader should return to **Waiting for tap...** automatically.
7. Tap **Use external reader**. The keyboard-wedge field should appear focused and stay focused after each submit.

Phone-to-phone payment:

1. On the passenger phone, open **Wallet → Pay with phone**. A pass should be created with a countdown.
2. On the driver phone, start the reader and hold the passenger phone against it.
3. The driver should show the green result with the passenger name, fare, and remaining balance.
4. Keep the passenger pass open and tap the same phone again. The driver should reject it with **Payment token already used**.
5. Wait for the passenger pass to expire (about two minutes) or force an expired token in the database, then tap again. The driver should reject it with **Payment token expired**.
6. Confirm the passenger wallet, trip history, notification, and operator revenue all update after a successful phone payment.

## Notes

- `INTERNET` permission is declared in the main manifest. Without it, release APKs cannot call the API — debug builds only work because Flutter adds the permission in the debug manifest.
- The iOS, macOS, web, Linux, and Windows folders are unused. Only Android is built.
- Changing an application ID after publishing creates a separate app; keep `com.dida.passenger_phone` and `com.dida.driver_phone` stable.
