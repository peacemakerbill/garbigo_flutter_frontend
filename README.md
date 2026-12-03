<p align="center">
  <img src="docs/images/garbigo-banner.svg" alt="Garbigo" width="100%"/>
</p>

# Garbigo Frontend

Garbigo is a smart, scalable garbage management platform designed to transform how waste is collected, tracked, and managed globally—just like ride-hailing platforms revolutionized transportation.

This repository contains the **Flutter frontend** for the Garbigo ecosystem.

---

## 🚀 Overview

Garbigo connects households, businesses, waste collectors, and recycling services into a seamless digital experience. The platform enables efficient waste collection, real-time tracking, and smarter environmental decisions.

### 🌱 Vision

To build a **global, intelligent waste management system** that makes cities cleaner, greener, and more efficient.

---

## Themes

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

**Sign in with GitHub** needs an OAuth app. Run with `--dart-define=GITHUB_CLIENT_ID=<id>` (and `--dart-define=GITHUB_REDIRECT_URI=<url>` if you set one). The app opens GitHub, then asks you to paste the code from the address you land on. Google and Facebook sign in use the SDK tokens as before.

**Regenerating images.** `python3 tool/app_icons.py` redraws every app icon. `python3 tool/readme_banner.py` redraws the animated banner above (needs `pip install pillow fonttools`).

---

## Connecting to the backend

The app talks to four services. Defaults point at localhost and can be changed at build time.

| Service | Default | Define |
| --- | --- | --- |
| Auth and social | http://localhost:8080 | AUTH_URL |
| Collection | http://localhost:8081 | COLLECTION_URL |
| Wallet and payments | http://localhost:8084 | WALLET_URL |
| M-Pesa name lookup | http://localhost:8090 | C2B_URL |

```bash
flutter pub get
./run.sh                                   # menus: platform, settings file, mode
./run.sh --platform web --env development  # web on port 3000, no questions
```

On Windows use `run.bat` (double click) or `.\run.ps1`. The settings files live in `config/env`, one per environment, and
[config/env/README.md](config/env/README.md) lists every key. The old command still works too:
`./run_web.sh --dart-define=WALLET_URL=http://localhost:8084`.

Every backend service must allow the web origin (http://localhost:3000 in development) through its CORS settings.

---

## 📱 Features

* 🔍 **On-demand Waste Pickup**
  Request garbage collection anytime, anywhere.

* 📍 **Real-time Tracking**
  Track garbage trucks and collection status live.

* 👤 **User Profiles**
  Manage addresses, schedules, and service preferences.

* 💳 **Digital Payments Integration**
  Seamless and secure transactions.

* 🗓️ **Scheduled Pickups**
  Plan recurring waste collection.

* 📊 **Smart Analytics (Upcoming)**
  Insights into waste generation and recycling habits.

* ♻️ **Eco-friendly Optimization**
  Encourages recycling and sustainable waste practices.

---

## 🏗️ Tech Stack

* **Framework:** Flutter
* **Language:** Dart
* **Architecture:** Scalable & modular mobile-first design
* **Backend Integration:** REST APIs (Garbigo backend services)

---

## ⚙️ Getting Started

### Prerequisites

* Flutter SDK installed
* Dart installed
* Android Studio / VS Code
* Emulator or physical device

### Installation

```bash
git clone https://github.com/peacemakerbill/garbigo_flutter_frontend.git
cd garbigo_frontend
flutter pub get
```

### Run the App

```bash
./run.sh                 # Linux, macOS, WSL, Git Bash
.\run.ps1                # Windows (or double click run.bat)
```

Plain `flutter run` also works and uses the localhost defaults.

### App icon

The icon (a waste bin with a leaf) is drawn by `python3 tool/app_icons.py`, which rewrites the web, Android, iOS, macOS,
Windows and Flatpak icons in one go. It needs `pip install pillow`.

### Linux package

`bash linux/flatpak/build_flatpak.sh` builds a Flatpak you can hand to other people, see [linux/flatpak/README.md](linux/flatpak/README.md).

---

## 📂 Project Structure

```
lib/
├── core/           # Core utilities and constants
├── features/       # Feature-based modules
├── services/       # API and external services
├── widgets/        # Reusable UI components
└── main.dart       # Entry point
```

---

## 🌍 Global Scalability

Garbigo is designed to scale across cities and countries with:

* Multi-region support
* Configurable service zones
* Localization-ready architecture
* Cloud-native backend integration

---

## 🔐 Security & Reliability

* Secure API communication
* Authentication & authorization support
* Scalable infrastructure for high demand

---

## 🤝 Contributing

Contributions are welcome!

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Open a pull request

---

## 📌 Roadmap

* 🚧 AI-powered waste prediction
* 🚧 Route optimization for collectors
* 🚧 IoT smart bin integration
* 🚧 Admin dashboard enhancements

---

## 📄 License

This project is licensed under the MIT License.

---

## 💡 About Garbigo

Garbigo is more than just a garbage collection app—it’s a **smart environmental infrastructure platform** aimed at solving global waste challenges using technology.

---
