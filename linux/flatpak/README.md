# Garbigo as a Flatpak

A Flatpak carries the libraries the app needs, so a person installs the app and nothing else. They only need Flatpak
itself, which most Linux desktops already have.

## Build it

On the machine that has Flutter:

```bash
sudo apt install flatpak flatpak-builder
bash linux/flatpak/build_flatpak.sh
```

The script gets the GNOME runtime, builds the app, packs it, checks that no library is missing, and writes
`build/garbigo.flatpak`. It uses `config/env/production.json` by default, so put your real service addresses there
first. For something to try on your own machine, use `bash linux/flatpak/build_flatpak.sh config/env/development.json`.

## Install and run it

```bash
flatpak install --user build/garbigo.flatpak
flatpak run com.garbigo.garbigo_frontend
```

## What is inside and what is not

Inside the Flatpak: GTK, libsecret for the saved sign in, and the file windows.

Still provided by the person's computer: the secret service that stores the saved sign in (GNOME Keyring or KWallet,
through the Flatpak portal) and Flatpak's own portal service, which opens links and files in other apps. Without a
secret service the app still works, but the sign in is not remembered after the app closes.

Permissions are listed under `finish-args` in `com.garbigo.garbigo_frontend.yml`.

## Files

| File | Job |
| --- | --- |
| `com.garbigo.garbigo_frontend.yml` | The Flatpak recipe |
| `build_flatpak.sh` | Builds and packs everything |
| `garbigo.sh` | Starts the app inside the Flatpak |
| `*.desktop`, `*.metainfo.xml`, `*.png` | The menu entry, the description and the icon |
