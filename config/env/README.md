# Environments

One JSON file per environment, handed to Flutter with `--dart-define-from-file`. Each file sets the address of the four Garbigo services.

| File | Use | Committed |
| --- | --- | :---: |
| `development.json` | The four services on your own computer | yes |
| `android-emulator.json` | The same, for the Android emulator (it reaches your computer at `10.0.2.2`) | yes |
| `staging.json` | A shared test backend. Placeholder addresses, replace them | yes |
| `production.json` | The live backend. Placeholder addresses, replace them | yes |
| `<anything>.local.json` | Your personal overrides, for example a real phone on your Wi-Fi | **no**, git ignores it |

## Keys

| Key | Service | Default when the key is missing |
| --- | --- | --- |
| `AUTH_URL` | Auth, profiles and social sign in | `http://localhost:8080` |
| `COLLECTION_URL` | Pickup and septic requests, schedules, complaints | `http://localhost:8081` |
| `WALLET_URL` | Wallet, deposits and payments | `http://localhost:8084` |
| `C2B_URL` | M-Pesa name lookup | `http://localhost:8090` |

Write each address with no trailing slash. A key you leave out falls back to its default, so a file can be as short as you like.

**A Flutter app ships inside the download, so anything in these files can be read by users.** Only addresses belong here. Never put a password, a secret or a private key in a file in this folder.

## Running

```bash
./run.sh                                  # pick a platform, a settings file and a mode from menus
./run.sh --platform web --env development # web on port 3000
./run.sh --platform android --env android-emulator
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

On a real phone `localhost` means the phone itself. Copy `development.json` to `phone.local.json` and replace `localhost` with your computer's address on the Wi-Fi, for example `http://192.168.1.20:8080`, in all four keys. Then run `./run.sh --env phone.local`.

## Browser rules (CORS)

A browser build is also checked by CORS. Collection, wallet and C2B accept any `localhost` or `127.0.0.1` port out of the box. For a hosted web build, add its address to `CORS_ALLOWED_ORIGINS` in each service's `.env`.

## Checklist before a release

- [ ] `production.json` has your real `https` addresses, with no `example.com` left.
- [ ] You searched the file for anything that looks like a secret and found nothing.
