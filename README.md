# Lad

**English** · [Беларуская](README.be.md) · [Русский](README.ru.md)

Lad shows what fills and slows down a Mac and deletes temporary files. It is free, needs no account and is in **beta**.

[Download for Mac](https://github.com/plotno-by/lad/releases/latest/download/lad_aarch64.dmg) · Apple Silicon, macOS 14 or later

## What it does

- **Disk:** free space, old downloads, large files, old Docker images, apps that you have not opened for a long time, leftovers of removed apps
- **Cleaning:** app caches, old builds of projects, package caches, temporary Xcode files, logs
- **Speed:** apps that start with the Mac, processes that take memory and processor time, forgotten browser tabs, extensions
- **Network:** external IP address, DNS, VPN, Wi-Fi, response time, download and upload speed
- **Security:** signs of widespread malware. This does not replace an antivirus

The languages are English, Belarusian and Russian.

## How the cleaning works

- Files are deleted forever, not to the Trash.
- “Clean now” shows what will be deleted and asks first.
- The automatic cleaning is off by default. It runs once a day or when the Mac is idle for over 10 minutes, and it waits while the Mac is busy.
- Everything that you exclude stays.
- Lad skips the files of running apps, projects in which a process works, and builds, Xcode files and logs changed in the last day.
- It deletes only known caches and the caches named after an app. Unknown folders stay.

## Network and privacy

Lad has no analytics and does not send lists of files, apps or tabs anywhere. It contacts:

| Service                          | Why                                      |
| -------------------------------- | ---------------------------------------- |
| Cloudflare                       | external IP address                      |
| Google, Apple, Wikipedia, Yandex | response time                            |
| Apple                            | speed check, only when you press “Check” |
| GitHub                           | updates of Lad                           |

These services see your IP address.

## Permissions

Lad works without them and shows less:

- **Full disk access:** attachments and forgotten Chrome tabs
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
