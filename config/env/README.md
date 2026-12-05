# Environments

One JSON file per environment, handed to Flutter with `--dart-define-from-file`. Each file sets the address of the five Garbigo services, and holds every other key the app reads, so you can see them all in one place. A key left empty counts as not set.

| File | Use | Committed |
| --- | --- | :---: |
| `development.json` | The services on your own computer | yes |
| `staging.json` | A shared test backend. Placeholder addresses, replace them | yes |
| `production.json` | The live backend. Placeholder addresses, replace them | yes |
| `development.local.json` | Your private copy of `development.json`, with your real ids and keys. It is the first one `run.sh` picks | **no**, git ignores it |

## Keys

| Key | Service | Default when the key is missing |
| --- | --- | --- |
| `AUTH_URL` | Auth, profiles and social sign in | `http://localhost:8080` |
| `COLLECTION_URL` | Pickup and septic requests, schedules, complaints | `http://localhost:8081` |
| `WALLET_URL` | Wallet, deposits and payments | `http://localhost:8084` |
| `MESSENGER_URL` | Chats, shared locations and calls | `http://localhost:8082` |
| `C2B_URL` | M-Pesa name lookup | `http://localhost:8090` |

Write each address with no trailing slash. A key you leave out falls back to its default, so a file can be as short as you like.

### Google Maps keys

The map draws with Google Maps when a key for the platform is set, and with OpenStreetMap otherwise, so the app works with no key at all. These three keys only draw map tiles on the phone or browser. Searching addresses, routes and ETAs run on the collection service with its own server key.

| Key | Platform | Where to get it |
| --- | --- | --- |
| `GOOGLE_MAPS_ANDROID_KEY` | Android | Google Cloud, Credentials, restrict to Android apps with the package name and SHA-1 |
| `GOOGLE_MAPS_IOS_KEY` | iOS | Restrict to iOS apps with the bundle id. Also put it in `ios/Flutter/Maps.xcconfig` |
| `GOOGLE_MAPS_WEB_KEY` | Web | Restrict to HTTP referrers, your site and `localhost:3000` |

Enable **Maps SDK for Android**, **Maps SDK for iOS** and **Maps JavaScript API** for the matching key. Put the keys in a `*.local.json` file (git ignores it), for example `development.local.json`, never in a committed file. A restricted key is still visible in the shipped app, which is why each one is limited to a single platform and app.

### Social sign in and map keys

Every environment file lists these, empty until you fill them. Google, Facebook and GitHub sign in need the public id of an app you create in each provider's console. These are ids, not secrets (the secrets live in the auth service `.env`). Real values go in a `*.local.json` file such as `development.local.json`, which git ignores. `bash garbigo-frontend-local-config.sh --google <id>` fills them for you.

| Key | Used for | Notes |
| --- | --- | --- |
| `GOOGLE_CLIENT_ID` | Google | The Web application client id. Phones and the browser flow both use it |
| `GOOGLE_REDIRECT_URI` | Google on web and desktop | `http://localhost:3000` in development. Must be listed under Authorized redirect URIs |
| `FACEBOOK_APP_ID` | Facebook | The App ID |
| `FACEBOOK_REDIRECT_URI` | Facebook on web and desktop | `http://localhost:3000` in development. Must be listed under Valid OAuth Redirect URIs |
| `GITHUB_CLIENT_ID` | GitHub | The OAuth app client id |
| `GITHUB_REDIRECT_URI` | GitHub | Optional. Leave empty to use the callback registered for the OAuth app |
| `GOOGLE_MAPS_ANDROID_KEY`, `GOOGLE_MAPS_IOS_KEY`, `GOOGLE_MAPS_WEB_KEY` | Maps | See the Google Maps keys section above |

On Android and iOS, Google and Facebook use their own SDK. On Linux and Windows the app opens the provider in the browser and catches the answer itself on `http://localhost:3000`, so there is nothing to paste. Stop the web version first, it uses the same port. On the web, set the redirect to `http://localhost:3000/auth.html` (the app ships that page) and list it in the provider console. On macOS, and if the browser does not come back within three minutes, the app shows a box where you paste the address you land on (the page may say it cannot be reached, which is fine). A provider whose key is empty shows a message that says which key to add. In `staging.json` and `production.json` the redirect addresses are placeholders: set them to the address your web app is served from.

**A Flutter app ships inside the download, so anything in these files can be read by users.** Only addresses belong here. Never put a password, a secret or a private key in a file in this folder.

## Running

```bash
./run.sh                                  # pick a platform, a settings file and a mode from menus
./run.sh --platform web --env development # web on port 3000
./run.sh --platform android --env development.local
.\run.ps1 -Platform windows -Env development   # Windows, or double click run.bat
```

Or call Flutter yourself:

```bash
flutter run -d chrome --web-port=3000 --dart-define-from-file=config/env/development.json
flutter build apk --release --dart-define-from-file=config/env/production.json
flutter build web --release --dart-define-from-file=config/env/production.json
```

> **Restart after every change.** Flutter reads these values only when the app launches. Hot reload and hot restart do not see an edited file: stop the app and run it again.

## A real phone

On a real phone `localhost` means the phone itself. In `development.local.json` replace `localhost` with your computer's address on the Wi-Fi, for example `http://192.168.1.20:8080`, in all five address keys, then run `./run.sh --env development.local`. The Android emulator reaches your computer at `10.0.2.2`, so use `http://10.0.2.2:8080` and so on there. Change them back for web and desktop.

## Browser rules (CORS)

A browser build is also checked by CORS. Collection, wallet and C2B accept any `localhost` or `127.0.0.1` port out of the box. For a hosted web build, add its address to `CORS_ALLOWED_ORIGINS` in each service's `.env`.

## Checklist before a release

- [ ] `production.json` has your real `https` addresses, with no `example.com` left.
- [ ] You searched the file for anything that looks like a secret and found nothing.
