---
title: Вкладки браузеров
version: 0.1.0
status: in-progress
updated: 2026-12-29
---

# Вкладки браузеров

Код: `Sources/Tabs.swift`, `Sources/TabControl.swift`, `Sources/BrowserMemory.swift`, `Sources/RowCard.swift`. Пока только в Lad New, не выпущено.

## Фичи

Список:

- Раздел «Browser tabs» показывает открытые вкладки Chrome и Safari, их сайты и память браузера.
- У вкладок Safari видна память каждой вкладки.
- Пока список открыт, Lad сверяет его с браузером каждые 5 секунд: новые вкладки появляются, закрытые пропадают. Если сменился только заголовок страницы, меняется только он.
- Когда список свёрнут или окно Lad не видно, этих проверок нет.

Close:

- Кнопка Close есть у каждой вкладки. Вкладка закрывается сразу, без вопроса.
- Chrome: Lad ищет вкладку по её номеру и адресу вместе.
- Safari номеров не даёт. Lad ищет по окну, месту и адресу. Если вкладку передвинули, Lad закроет её, только когда в окне нет другой с тем же адресом.
- Если на вкладке уже другая страница, Lad её не закрывает и обновляет список.

## Память вкладок Chrome

Надёжного способа для обычного Chrome нет, поэтому видна только память всего браузера.

- AppleScript в Chrome не сообщает, какой процесс у вкладки.
- `chrome.processes` это умеет, но в обычном Chrome доступен только расширениям из списка Google. Остальным нужен Chrome Dev.
- Сопоставлять вкладки с процессами по порядку, как RAMBar, нельзя: числа окажутся не у тех вкладок.
- Своё расширение может узнать только память JavaScript, без картинок и самой страницы.
- Точные числа есть в самом Chrome: Window → Task Manager.

## Проверено на пробных

- Свои вкладки в Chrome и Safari: новые появились в списке, Close закрыл именно их.
- Две вкладки с одним адресом: закрылась та, что нужна.
- Чужой адрес, уже закрытая и передвинутая вкладка: лишнее не закрылось.
- Нагрузка: с открытым списком Lad вместе со своими запросами занимал около 4% одного ядра, как и со свёрнутым.

## Не проверено

- Вкладка, которая спрашивает «Покинуть сайт?».

## Репозитории

Код не копировали.

- [andrewbakercloudscale/system-sentinel](https://github.com/andrewbakercloudscale/system-sentinel) (MIT): [закрывает вкладку Chrome по номеру](https://github.com/andrewbakercloudscale/system-sentinel/blob/ceee7ae3d3dba30b6c561d051b4d5fc129039034/Sources/SystemSentinel/ChromeTabs.swift#L85-L93). Lad ещё сверяет адрес.
- [chromium/chromium](https://github.com/chromium/chromium): [что AppleScript знает о вкладке](https://github.com/chromium/chromium/blob/main/chrome/browser/ui/cocoa/applescript/tab_applescript.mm), [кому доступен `chrome.processes`](https://github.com/chromium/chromium/blob/main/extensions/common/api/_permission_features.json#L631-L640).
- [MaxGhenis/rambar](https://github.com/MaxGhenis/rambar): [сам пишет, что связь вкладки с процессом приблизительная](https://github.com/MaxGhenis/rambar/blob/060219255e678d4ce0158107bdb2025a2c6803f8/RAMBar/RAMBar/ProcessMonitor.swift#L217-L218).

## Changelog

### 0.1.0 - 2026-12-29

- Добавлено: кнопка Close у каждой вкладки.
- Добавлено: список сам обновляется, пока он открыт.
- Проверено: память отдельной вкладки обычного Chrome надёжно узнать нельзя.
