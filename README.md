<p align="center">
  <img src="docs/assets/banner.svg" width="100%" alt="Garbigo App: the Flutter app for the Garbigo smart waste platform"/>
</p>

<div align="center">

[![Flutter 3.x](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart 3.4+](https://img.shields.io/badge/Dart-3.4+-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Riverpod state](https://img.shields.io/badge/Riverpod-state-0A3B30?style=for-the-badge)](https://riverpod.dev)
[![Google Maps or OpenStreetMap](https://img.shields.io/badge/Google_Maps-or_OpenStreetMap-4285F4?style=for-the-badge&logo=googlemaps&logoColor=white)](https://developers.google.com/maps)
![Platforms Android iOS Web Desktop](https://img.shields.io/badge/Platforms-Android_iOS_Web_Desktop-0C7A5B?style=for-the-badge)

![go_router navigation](https://img.shields.io/badge/go__router-navigation-0A3B30?style=flat-square)
![dio HTTP](https://img.shields.io/badge/dio-HTTP-0A3B30?style=flat-square)
![flutter_map OSM fallback](https://img.shields.io/badge/flutter__map-OSM_fallback-0A3B30?style=flat-square)
![STOMP chat socket](https://img.shields.io/badge/STOMP-chat_socket-0C7A5B?style=flat-square)
![Themes 10](https://img.shields.io/badge/Themes-10-D9962B?style=flat-square)
[![Last commit](https://img.shields.io/github/last-commit/peacemakerbill/garbigo_flutter_frontend?style=flat-square&color=0C7A5B)](https://github.com/peacemakerbill/garbigo_flutter_frontend/commits/main)
[![Issues](https://img.shields.io/github/issues/peacemakerbill/garbigo_flutter_frontend?style=flat-square&color=0C7A5B)](https://github.com/peacemakerbill/garbigo_flutter_frontend/issues)
[![Stars](https://img.shields.io/github/stars/peacemakerbill/garbigo_flutter_frontend?style=flat-square&color=0C7A5B)](https://github.com/peacemakerbill/garbigo_flutter_frontend/stargazers)

**[Quick start](#quick-start)** &nbsp;|&nbsp; **[Platform](#at-a-glance)** &nbsp;|&nbsp; **[Features](#features)** &nbsp;|&nbsp; **[Maps](#maps-and-navigation)** &nbsp;|&nbsp; **[Messages](#messages)** &nbsp;|&nbsp; **[Backend](#connecting-to-the-backend)** &nbsp;|&nbsp; **[Themes](#themes)** &nbsp;|&nbsp; **[Troubleshooting](#troubleshooting)**

</div>

<img src="docs/assets/divider.svg" width="100%" alt=""/>

**Garbigo App** is the Flutter front end of the Garbigo smart waste platform. One codebase runs on Android, iOS, the web and the desktop, and it shows each person the screens for their role: clients book pickups and septic services and follow the truck on a map, collectors get an optimised route with turn by turn navigation, and operations, finance and support staff run the business. It talks to the five Garbigo services and holds no business logic of its own.

<img src="docs/assets/platform.svg" width="100%" alt="The Garbigo platform: the Flutter app talks to the auth, collection, messenger, wallet and C2B services. The app is highlighted."/>

<a id="at-a-glance"></a>

## <img src="docs/assets/icons/target.svg" width="30" height="30" align="top" alt=""/> At a glance

| | |
|---|---|
| **Repository** | `garbigo_flutter_frontend` |
| **Framework** | Flutter, Dart 3.4 or newer |
| **State and routing** | Riverpod (`StateNotifier`), `go_router` |
| **Network** | `dio` with a bearer token interceptor per service, `web_socket_channel` for chat |
| **Maps** | `google_maps_flutter` when a key is set, `flutter_map` with OpenStreetMap otherwise |
| **Storage** | `flutter_secure_storage` for the token, `shared_preferences` for the theme |
| **Talks to** | Auth `8080`, Collection `8081`, Messenger `8082`, Wallet `8084`, C2B `8090` |
| **Targets** | Android, iOS, web, Linux, macOS, Windows. A Flatpak build is included for Linux |

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="quick-start"></a>

## <img src="docs/assets/icons/rocket.svg" width="30" height="30" align="top" alt=""/> Quick start

<img src="docs/assets/quickstart.svg" width="100%" alt="Three steps: clone, configure, run"/>

### What you need

| Tool | Version | Check with |
|---|---|---|
| Flutter | 3.22 or newer, with Dart 3.4+ | `flutter --version` |
| Android Studio or VS Code | any recent | for emulators and the editor |
| An emulator, a phone or a browser | | `flutter devices` |
| The Garbigo services | at least auth (`8080`) | `curl http://localhost:8080/health` |

Run `flutter doctor` once and fix anything it flags for the platforms you want.

### Run it

```bash
git clone https://github.com/peacemakerbill/garbigo_flutter_frontend.git
cd garbigo_flutter_frontend
flutter pub get
./run.sh                                    # menus: platform, settings file, mode
```

On Windows use `run.bat` (double click) or `.\run.ps1`. To skip the menus: `./run.sh --platform web --env development` serves the web build on port 3000. Plain `flutter run` also works and uses the localhost defaults.

For the Android emulator, change the five addresses in `config/env/development.local.json` to `10.0.2.2` (the emulator reaches your computer there). For a real phone, use your computer's address on the Wi-Fi instead, then run `./run.sh --env development.local`. Change them back to `localhost` for web and desktop.

### Check that it works

The sign in screen appears with the animated Garbigo logo. Create an account, verify the email, and sign in. If the screen says it cannot reach the server, see [Troubleshooting](#troubleshooting).

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="features"></a>

## <img src="docs/assets/icons/bolt.svg" width="30" height="30" align="top" alt=""/> Features

| Area | What the app does |
|---|---|
| Pickups and septic services | Book with an address picked on the map, choose a collector, agree a price, pay from the wallet, confirm or dispute, rate |
| Repeating pickups and saved places | Standing schedules, and home or office addresses for one tap booking |
| Collector tools | Jobs, nearby open work, an optimised route for the day, and turn by turn navigation |
| Live tracking | The client sees the collector on the map with distance and arrival time |
| Messages | Chat between clients, collectors and staff, with shared pins and live locations |
| Wallet | Balance, deposits, payouts, transfers and the ledger, with M-Pesa and card top ups |
| Social | Profiles, follows, likes and reviews, collector applications |
| Staff consoles | Dashboards for admin, operations, finance and support, with search, assignment and reports |
| Themes | Ten animated themes, remembered on the device |

### What each role sees

| Role | Sections in the sidebar |
|---|---|
| Client | Home, Request pickup, My pickups, Request septic service, My septic services, Collectors, Repeating pickups, Saved places, Complaints, Messages, Map lookup |
| Collector | Today, Pickup jobs, Septic jobs, Route today, Open pickups nearby, Open septic nearby, Complaints, Messages, Map lookup |
| Admin | Command centre, Live operations, Analytics, Pickups, Septic services, Repeating pickups, Complaints, Ratings, Users, Collector applications, Security centre, Edit accounts, Money and disputes, Money overview, Wallets, Needs a decision, Gateway balances, System health, Messages, Map lookup. See [the administrator workspace](#the-administrator-workspace) |
| Operations | Overview, Pickups, Septic services, Repeating pickups, Complaints, Needs a decision, Wallets, Messages, Map lookup |
| Finance | Money, Deposits, Payouts, Transfers, Payments, Ledger, Wallets, Gateway balances, Needs a decision, Request revenue |
| Support | Overview, Complaints, Customers, Pickups, Septic services, Messages |

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="the-administrator-workspace"></a>

## <img src="docs/assets/icons/shield.svg" width="30" height="30" align="top" alt=""/> The administrator workspace

The sidebar is grouped into Command, Operations, People and security, Money and System. Every figure comes from a live endpoint. A section whose service is down is left out, never shown as zeros.

| Page | What it gives an administrator | Served by |
|---|---|---|
| Command centre | What needs a person (late jobs, disputes, open complaints, applications, parts that are down), then the last 30 days against the 30 before: requests, completion rate, paid jobs, clients, ratings, time to complete, status, busiest hours, top areas, people and health | Collection `/admin/analytics/overview`, `/admin/ops/live`, `/admin/system/health`, auth `/users/admin/overview`, wallet reports |
| Live operations | One map of every collector sharing a position and every open job, refreshed every 15 seconds. Late jobs are red. Select a job and choose a collector, free and nearest ones first | Collection `/admin/ops/live`, `PUT /admin/{kind}/{id}/assign` |
| Analytics | Any period from 7 days to a year, each figure with its change against the period before, daily trend, hours, weekdays, areas, waste types, ratings, new against returning clients. The daily figures copy as CSV | Collection `/admin/analytics/overview?days=` |
| Collector applications | The review queue, oldest first: pick one up, verify or reject documents, ask for changes, add internal notes, approve | Auth `/collector-applications` |
| Security centre | Sign-ins and failures, risk levels, sessions, trusted devices, events by kind, the latest security events, accounts by role and state | Auth `/security/admin/summary`, `/users/admin/overview` |
| Money and disputes | Deposits and payouts waiting for review, disputed jobs, failed payments, open complaints, wallet balances and commission | Wallet reports and reconciliation, collection `/admin/collections` and `/admin/sewage-requests` |
| System health | MongoDB, Redis, RabbitMQ and the auth, wallet, messenger and M-Pesa services with response times, data sizes, and the audit log of every change made through the admin routes | Collection `/admin/system/health`, `/admin/audit` |

The charts are drawn by the app, so no chart package is added. Hover or drag across a trend chart to read a day.

Needs collection-service, auth-service and wallet-service from the same release, because the pages call endpoints added together. A service that is older answers `404`, so the pages that need it show an error or leave that section out.

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="maps-and-navigation"></a>

## <img src="docs/assets/icons/map.svg" width="30" height="30" align="top" alt=""/> Maps and navigation

All maps use one widget, `GarbigoMap` in `lib/features/maps/garbigo_map.dart`. It draws **Google Maps** on Android, iOS and the web when a key for that platform is set, and **OpenStreetMap** everywhere else, so the app works with no key at all. Address search, directions, ETA and route optimisation always run on the collection service, which holds the server key. The app never sees it.

| Screen | Who | What it does |
|---|---|---|
| Request map (tap a pickup) | Client | Shows the collector, the road still to drive, distance, time and arrival. Refreshes every 15 seconds. A button opens a chat with the collector |
| Request map (tap a pickup) | Collector, staff | The route from where you are to the pickup, with turns, walking or driving, and buttons to open Google Maps, Waze or Apple Maps |
| Route today | Collector | The day's accepted and started jobs in the best visiting order. Start navigation to follow the phone, read the next turn and plan again when you leave the route |
| Map lookup | Everyone | Search an address, tap the map to read the address at a point, and get directions |
| Address field | Everyone | Suggestions while you type, with one billing session per search |

### Turn Google Maps on

1. Enable **Maps SDK for Android**, **Maps SDK for iOS** and **Maps JavaScript API** in Google Cloud. Search, directions and ETA use the server key described in the collection service README.
2. Create one key per platform and restrict each: Android by package name and SHA-1, iOS by bundle id, web by HTTP referrer (your site and `localhost:3000`).
3. Put them in a settings file that git ignores, for example `config/env/development.local.json`:

```json
{
  "AUTH_URL": "http://localhost:8080",
  "COLLECTION_URL": "http://localhost:8081",
  "MESSENGER_URL": "http://localhost:8082",
  "WALLET_URL": "http://localhost:8084",
  "C2B_URL": "http://localhost:8090",
  "GOOGLE_MAPS_ANDROID_KEY": "your android key",
  "GOOGLE_MAPS_IOS_KEY": "your ios key",
  "GOOGLE_MAPS_WEB_KEY": "your web key"
}
```

4. For iOS also copy `ios/Flutter/Maps.xcconfig.example` to `ios/Flutter/Maps.xcconfig` and put the iOS key after the equals sign. The file is ignored by git. Android reads the key from the same settings file through `build.gradle.kts`, so there is nothing else to edit.
5. Run with `./run.sh --env development.local`.

**Never commit a key.** `*.local.json` and `Maps.xcconfig` are in `.gitignore`. A key in a shipped app can be read by anyone, so restrict each one to its platform and app in Google Cloud.

Location permission is requested the first time a screen needs your position. The iOS text is in `ios/Runner/Info.plist` and the Android permissions are in `AndroidManifest.xml`.

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="messages"></a>

## <img src="docs/assets/icons/chat.svg" width="30" height="30" align="top" alt=""/> Messages

The **Messages** section is a chat client for the [messenger service](https://github.com/peacemakerbill/garbigo-messenger-service). A chat between a client and a collector opens by itself when the collector is assigned. People can also start one from a request.

* Live delivery uses a STOMP connection over a plain WebSocket to `/ws-messenger` (`lib/features/messenger/stomp_client.dart`). It reconnects with a growing pause. If the socket cannot connect, the thread still refreshes every 20 seconds.
* Messages are sent over REST, so a message is never lost to a dropped socket.
* The plus button in a thread sends a pin, or shares a live location for 15 minutes or an hour. A shared place shows a small map and a "Get directions" button.
* The socket opens with the signed in token and reopens when someone else signs in.

Set `MESSENGER_URL` (`http://localhost:8082` by default, `http://10.0.2.2:8082` on the Android emulator).

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="connecting-to-the-backend"></a>

## <img src="docs/assets/icons/plug.svg" width="30" height="30" align="top" alt=""/> Connecting to the backend

The app talks to five services. Defaults point at localhost and can be changed per environment.

| Service | Default | Define |
|---|---|---|
| Auth and social | `http://localhost:8080` | `AUTH_URL` |
| Collection | `http://localhost:8081` | `COLLECTION_URL` |
| Messenger | `http://localhost:8082` | `MESSENGER_URL` |
| Wallet and payments | `http://localhost:8084` | `WALLET_URL` |
| M-Pesa name lookup | `http://localhost:8090` | `C2B_URL` |

Settings live in `config/env`, one JSON file per environment, and [config/env/README.md](config/env/README.md) lists every key. They are passed with `--dart-define-from-file`, so `./run.sh` does it for you. To run by hand:

```bash
flutter run --dart-define-from-file=config/env/development.json
flutter build web --release --dart-define-from-file=config/env/production.json
```

Flutter reads these values only when the app starts, so stop and run it again after editing a file. Every backend service must allow the web origin (`http://localhost:3000` in development) through CORS. Collection, wallet and C2B accept any `localhost` port out of the box. A hosted web build must be added to `CORS_ALLOWED_ORIGINS` in each service.

**Social sign in** needs the public id of an app in each provider's console. Put `GOOGLE_CLIENT_ID`, `FACEBOOK_APP_ID` and `GITHUB_CLIENT_ID` (and, for web and desktop, `GOOGLE_REDIRECT_URI` and `FACEBOOK_REDIRECT_URI`, default `http://localhost:3000`) in a `config/env/*.local.json` file. On Android and iOS, Google and Facebook use their own SDK. On Linux and Windows the app opens the provider in the browser and catches the answer itself on `http://localhost:3000` (stop the web version first, it uses the same port), so there is nothing to copy. On the web the same thing works when the redirect address is `http://localhost:3000/auth.html`. If the browser does not come back within three minutes, the app offers a paste box as a last resort. The secrets stay in the auth service `.env`. See `config/env/README.md`.

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="themes"></a>

## <img src="docs/assets/icons/palette.svg" width="30" height="30" align="top" alt=""/> Themes

Ten original themes ship with the app. Each one is more than a recolor: it has its own palette, its own typeface pairing, its own corner radius and its own animated pattern drawn in code. Open the palette button on the sign-in screen to switch. The choice is remembered on the device. Surfaces are flat with hairline borders, and the hero panels on the sign-in screen and the wallet carry a small illustrated scene of bins, a collection truck and a route.

<p align="center">
  <img src="docs/images/garbigo-themes.png" alt="Ten Garbigo themes" width="100%"/>
</p>

| Theme | Mood | Type | Background |
| --- | --- | --- | --- |
| Mintwave | light | Plus Jakarta Sans | rolling waves |
| Citrus Grove | light | Fraunces | pulsing hexagons |
| Nimbus | light | Space Grotesk | drifting contours |
| Peony Rush | light | DM Sans | rising bubbles |
| Dune Glow | light | Fraunces | layered dunes under a slow sun |
| Night Bloom | dark | Space Grotesk | twinkling constellation |
| Deep Current | dark | Space Grotesk | flowing streams |
| Voltage | dark | JetBrains Mono | live circuit traces |
| Cinder Glow | dark | Fraunces | rising sparks |
| Aurora Veil | dark | Plus Jakarta Sans | polar ribbons |

Animation stops automatically when the device asks for reduced motion. Fonts are bundled in `assets/fonts` (all under the SIL Open Font License), so the app looks the same offline.

**Social sign in** needs the public id of an app in each provider's console. Put `GOOGLE_CLIENT_ID`, `FACEBOOK_APP_ID` and `GITHUB_CLIENT_ID` (and, for web and desktop, `GOOGLE_REDIRECT_URI` and `FACEBOOK_REDIRECT_URI`, default `http://localhost:3000`) in a `config/env/*.local.json` file. On Android and iOS, Google and Facebook use their own SDK. On Linux and Windows the app opens the provider in the browser and catches the answer itself on `http://localhost:3000` (stop the web version first, it uses the same port), so there is nothing to copy. On the web the same thing works when the redirect address is `http://localhost:3000/auth.html`. If the browser does not come back within three minutes, the app offers a paste box as a last resort. The secrets stay in the auth service `.env`. See `config/env/README.md`.

**Regenerating images.** `python3 tool/app_icons.py` redraws every app icon. `python3 tool/readme_banner.py` redraws the animated banner above (needs `pip install pillow fonttools`). `python3 tool/launch_images.py` redraws the native launch screen logos for Android and iOS.

**Launch screen and logo.** Every launch screen is the same deep green (`0A3B30`) with the Garbigo bin in the middle: the native Android and iOS launch screens, the loading page in `web/index.html` and the animated splash in `lib/core/widgets/garbigo_splash.dart`, so the hand over is one continuous screen. The splash plays on every cold start for about three seconds, tap skips it, and it does not move when the system's reduce motion setting is on. The logo sits at the top right of every dashboard bar and app bar (`lib/core/widgets/brand_badge.dart`).

---

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="project-structure"></a>

## <img src="docs/assets/icons/folder.svg" width="30" height="30" align="top" alt=""/> Project structure

```text
lib/
  main.dart            Entry point, splash with the animated logo
  routing/             go_router configuration and role guards
  core/
    config/            AppConfig: service addresses and map keys
    network/           dio clients per service, error messages
    theme/             Palettes, theme controller, ten themes
    widgets/           Panel, GarbigoMark and GarbigoLoader, animated backdrops
  features/
    auth/              Sign in, sign up, verification, social login
    profile/           Profile and collector application
    social/            Follows, likes, reviews
    location/          Live location sharing
    maps/              GarbigoMap, address search, directions, route and navigation
    messenger/         Chat list, thread, STOMP client, location bubbles
    wallet/            Balance, deposits, transfers
    workspace/         The role based sidebar, lists and forms for requests
    admin/             Administrator command centre, live map, analytics, security, applications, system
    dashboards/        Admin, operations, finance, support and client dashboards
assets/                Fonts (bundled, SIL Open Font License) and images
config/env/            One JSON file per environment
tool/                  app_icons.py, launch_images.py, readme assets
linux/flatpak/         Flatpak packaging
android/ ios/ web/ macos/ windows/ linux/
```

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="the-garbigo-logo"></a>

## <img src="docs/assets/icons/image.svg" width="30" height="30" align="top" alt=""/> The Garbigo logo

The mark is a wheeled bin with an amber lid and a forward chevron. `GarbigoMark` draws it on a flat tile or alone, and `GarbigoLoader` is the animated version: the wheels roll, the bin bobs, the lid rocks and the chevron pushes forward. The loader shows on the splash screen and in every loading panel.

`python3 tool/app_icons.py` redraws every app icon from the same geometry (web, Android, iOS, macOS, Windows and Flatpak) and needs `pip install pillow`. `python3 tool/launch_images.py` redraws the native launch logos. `python3 tool/readme_banner.py` redraws the themes picture.

### Linux package

`bash linux/flatpak/build_flatpak.sh` builds a Flatpak you can give to other people. See [linux/flatpak/README.md](linux/flatpak/README.md).

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="security"></a>

## <img src="docs/assets/icons/shield.svg" width="30" height="30" align="top" alt=""/> Security

* The token is kept in secure storage (Keychain on iOS, Keystore on Android) and sent only to the Garbigo services.
* `config/env` files hold addresses only. A Flutter app ships inside the download and anything in it can be read, so never put a secret in them.
* Map keys are restricted per platform in Google Cloud. The server key for search, routes and ETA stays on the collection service.
* Role screens are guarded in the router, and every call is checked again by the service that owns the data.

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="troubleshooting"></a>

## <img src="docs/assets/icons/bug.svg" width="30" height="30" align="top" alt=""/> Troubleshooting

| Symptom | Likely cause and fix |
|---|---|
| Cannot reach the server on a phone | `localhost` is the phone itself. Put your computer's address in `development.local.json`, and allow the ports in your firewall |
| Cannot reach the server on the Android emulator | Put `10.0.2.2` instead of `localhost` in the five addresses of `development.local.json`. The emulator reaches your computer there |
| Web build fails with a CORS error | The service does not allow the web origin. Add it to `CORS_ALLOWED_ORIGINS` in the service's `.env` and restart it |
| Edited a settings file but nothing changed | Flutter reads `--dart-define` values at launch. Stop the app and run it again |
| `401` after signing in | The services use different `JWT_SECRET` values. They must all match the auth service |
| The map shows OpenStreetMap although a key is set | The key is for another platform, the file is not the one you ran with, or the Maps SDK is not enabled for that key |
| Grey Google map on Android | The Android key is restricted to a different package name or SHA-1 |
| Blank Google map on the web | The web key is restricted to another referrer, or Maps JavaScript API is not enabled |
| iOS map is blank | `ios/Flutter/Maps.xcconfig` is missing or empty. Copy it from the example and rebuild |
| Search suggestions never appear | The collection service is down or `/api/v1/maps/status` fails. Open it in the console |
| Chat says offline | The messenger is not running or `MESSENGER_URL` is wrong. Messages still send over REST |
| Location is not found | Allow location permission in the system settings and turn on location services |

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="roadmap"></a>

## <img src="docs/assets/icons/compass.svg" width="30" height="30" align="top" alt=""/> Roadmap

* AI powered waste prediction
* Push notifications for assignments and arrival
* IoT smart bin integration
* Photo proof of collection and voice notes in chat

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="contributing"></a>

## <img src="docs/assets/icons/git.svg" width="30" height="30" align="top" alt=""/> Contributing

1. Fork the repository and create a branch: `git checkout -b feature/short-name`.
2. Make the change and keep it small and focused. Match the style of the code around it.
3. Build before you push. For the Java services run `./mvnw -q -DskipTests compile`; for the Flutter app run `flutter analyze`.
4. Write a commit message that says what changed and why, in the imperative: `Add route optimisation to collector trips`.
5. Open a pull request against `main` and describe how you tested it.

Never commit secrets. Keep keys in `.env` files that are ignored by git, and share only the `.env.example` template.

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="license"></a>

## <img src="docs/assets/icons/book.svg" width="30" height="30" align="top" alt=""/> License

This project is licensed under the MIT License. See [LICENSE](LICENSE).

<img src="docs/assets/divider.svg" width="100%" alt=""/>

<a id="author"></a>

## <img src="docs/assets/icons/user.svg" width="30" height="30" align="top" alt=""/> Author

**Bill Graham Peacemaker**, Nairobi, Kenya. Backend and mobile engineer building the Garbigo smart waste platform.

[![GitHub](https://img.shields.io/badge/GitHub-peacemakerbill-181717?style=flat-square&logo=github&logoColor=white)](https://github.com/peacemakerbill)

Questions, bug reports and ideas are welcome as [issues](https://github.com/peacemakerbill/garbigo_flutter_frontend/issues).
