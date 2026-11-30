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

## Notes

- `INTERNET` permission is declared in the main manifest. Without it, release APKs cannot call the API — debug builds only work because Flutter adds the permission in the debug manifest.
- The iOS, macOS, web, Linux, and Windows folders are unused. Only Android is built.
- Changing an application ID after publishing creates a separate app; keep `com.dida.passenger_phone` and `com.dida.driver_phone` stable.
