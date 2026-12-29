# Lad

**English** · [Беларуская](README.be.md) · [Русский](README.ru.md)

Lad shows what fills and slows down a Mac and deletes temporary files. It is free, needs no account and is in **beta**.

[Download for Mac](https://github.com/plotno-by/lad/releases/latest/download/lad_aarch64.dmg) · Apple Silicon, macOS 14 or later

![Window of Lad: free disk space, the load of the Mac and the list of the sections with their sizes](web/public/window-en.webp)

## What it does

- **Disk:** free space, large files, downloads, the Trash, duplicates, attachments, device backups, Docker images
- **Cleaning:** logs, app and package caches, leftovers of removed apps, and at your choice project builds and dependencies, Cargo sources, Docker images, Xcode device files, duplicates and the Trash
- **Apps:** removal of apps together with their data, browser extensions, apps that start with the Mac
- **Load:** RAM, CPU and GPU, processes and browser tabs that you can quit and close
- **Network:** external IP address, DNS, VPN, Wi-Fi
- **Security:** signs of widespread malware. This does not replace an antivirus

The languages are English, Belarusian and Russian.

## How the cleaning works

- Leftovers of apps, duplicates and Xcode device files go to the Trash. Everything else is deleted forever.
- “Clean now” lets you choose what to delete and asks first.
- The automatic cleaning is off by default and shows what it will delete before you turn it on: logs, caches and leftovers of removed apps. It runs once a day or when the Mac is idle for over 10 minutes, and it waits while the Mac is busy.
- Everything that you exclude stays.
- Lad skips the files of running apps, projects in which a process works, and builds, Xcode files and logs changed in the last day.
- It deletes only known caches and the caches named after an app. Unknown folders stay.

## Network and privacy

Lad has no analytics and does not send lists of files, apps or tabs anywhere. It contacts:

| Service                          | Why                                                          |
| -------------------------------- | ------------------------------------------------------------ |
| Cloudflare                       | external IP address                                          |
| Google, Apple, Wikipedia, Yandex | internet check, only when the external IP address is unknown |
| GitHub                           | updates of Lad                                               |

These services see your IP address.

## Permissions

Lad works without them and shows less:

- **Full disk access:** attachments, the Trash and when each browser tab was last open
- **Location:** the name of the Wi-Fi network, macOS gives it only with this permission
- **Automation:** the list of browser tabs and login items
- **Work in the background:** automatic cleaning

## Build

You need the Xcode command line tools.

```bash
./build.sh
```

This creates `build/Lad New.app`, a development version with its own settings. `./build.sh release` signs `build/Lad.app` with the certificate from `APPLE_SIGNING_IDENTITY`, sends it to Apple for notarization and creates the disk image `build/lad_aarch64.dmg`.

The user agreement is in `Resources/agreement.json`. To change it, increase `version` and describe the changes in `changes`: the app shows them and asks everybody to accept the new version.

## License

[PolyForm Strict 1.0.0](LICENSE) with [additional permissions](ADDITIONAL-PERMISSIONS.md). The font [Commissioner](Resources/OFL.txt) and the malware signs of [osquery](Resources/osquery-LICENSE.txt) have their own licenses.
