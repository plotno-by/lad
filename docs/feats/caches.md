---
title: Очистка кешей
version: 0.2.0
status: in-progress
updated: 2026-12-29
---

# Очистка кешей

Код: `Sources/Caches.swift`, `Sources/Clean.swift`, `Sources/Erasing.swift`. Пока только в Lad New, не выпущено.

## Решение

- Все кеши стоят в одном разделе «Caches». В «Junk files» остались журналы программ и временные файлы Xcode.
- «Clean now» и автоочистка удаляют только то, что программа скачает или соберёт заново.
- Программа не должна работать во время очистки её кеша. Lad сам программы не закрывает.

## Фичи

- Кеши одной программы собраны в одну строку, даже если лежат в разных папках.
- Если программа открыта, размер всё равно виден, под названием написано «Quit … to clean». В сумму «Clean now» такой кеш не входит.
- Lad узнаёт открытую программу по файлам, которые она держит открытыми.
- npm, bun и Yarn мешают очистке, только когда что-то устанавливают. Запущенный сервер на bun не мешает.
- Кеши меньше 1 МБ собраны в строку «Other apps».
- Строку можно исключить. Исключения версии 0.4.0 продолжают действовать для тех же папок.

Что чистится:

- Браузеры: Chrome и Firefox.
- Программы на Chromium и Electron: Linear, Visual Studio Code, Obsidian, Miro и другие. Только папки кеша.
- Программы, чей кеш назван идентификатором программы.
- npm, bun, Yarn, Homebrew, pip, Go, TypeScript, скачанные архивы Cargo.

Исходники Cargo:

- Стоят отдельной строкой «Cargo sources». «Clean now» и автоочистка их не удаляют.
- Кнопка Remove спрашивает подтверждение и предупреждает: без интернета проекты на Rust могут не собраться, пока Cargo не скачает исходники снова.
- Пока Cargo работает, Lad их не удаляет и говорит об этом.

Что Lad не трогает:

- Данные сайтов и программ рядом с кешем: Service Worker, Local Storage, входы.
- `~/.m2`: там бывают свои собранные пакеты.
- Скачанные обновления программ, кеши macOS и самого Lad.

## На что опирались

- [Mole](https://github.com/tw93/Mole/blob/main/lib/clean/dev.sh): какие папки чистить, почему исходники Cargo отдельно.
- [BleachBit](https://github.com/bleachbit/bleachbit/blob/master/cleaners/google_chrome.xml): кеши Chrome.
- [Cargo Home](https://doc.rust-lang.org/cargo/guide/cargo-home.html), [npm cache](https://docs.npmjs.com/cli/v11/commands/npm-cache), [bun](https://bun.com/docs/pm/global-cache).

## Changelog

### 0.2.0, 2026-12-29

- Remove у каждой строки, см. `file-removal.md`.
- У Cargo sources кнопка называется Remove.

### 0.1.0, 2026-12-29

- Раздел «Caches», размеры при открытых программах, кеши программ на Chromium.
- Исходники Cargo удаляются только своей кнопкой и после подтверждения.
