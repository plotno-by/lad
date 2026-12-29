---
title: Удаление приложений Chrome и Safari (PWA)
version: 1.0.0
status: done
updated: 2026-12-29
---

# Удаление приложений Chrome и Safari (PWA)

Код: `Sources/WebApp.swift`, `Sources/Removal.swift`, `Sources/Disk.swift`, `Sources/Questions.swift`. Выпущено в Lad 0.5.0.

Общие правила раздела «Apps» (вопрос перед удалением, закрытие запущенного приложения, автоочистка, Exclude) описаны в [apps-removal.md](apps-removal.md). Здесь только отличия.

## Решение

Из приложений, которые установлены через браузер, Lad удаляет только приложения Safari и браузеров на Chromium (Chrome, Edge, Brave и другие). Так решил пользователь.

## Фичи

Chromium:

- Приложения видны в разделе «Apps» с названием браузера, например «Chrome site».
- Окно предупреждает: данные остаются в браузере, и он может вернуть приложение. Удалить его совсем можно на `chrome://apps`, в Edge на `edge://apps`.
- Чекбокса «Remove data» нет: данные хранит браузер.
- Обновление браузера удалённое приложение не возвращает. Оно вернётся, если открыть сайт как приложение из самого браузера.

Safari:

- Remove убирает в Корзину и приложение («Добавить в Dock»), и его данные. Чекбокс «Remove data» можно снять, тогда данные останутся.
- Для данных нужен полный доступ к диску. Без него удаляется только приложение, и окно об этом говорит.

## Чего ещё нет

- В списке не видно, что приложение установлено из Safari. У приложений Chrome под названием написано «Chrome site», а у приложений Safari нет такой подписи.

## Репозитории

Удаление приложений Chrome написано до того, как они нашлись. По ним сделаны узнавание приложений, предупреждение и удаление данных Safari. Код не копировали.

- [chromium/chromium](https://github.com/chromium/chromium): [обновление не создаёт удалённое приложение](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/web_applications/os_integration/mac/web_app_shortcut_mac.mm#L294-L304), [запуск из Chrome создаёт его заново](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/apps/app_shim/app_shim_host_mac.cc#L173-L183).
- [TuguiDragos/Peel](https://github.com/TuguiDragos/Peel) (GPL-3.0): [узнаёт приложения любого браузера на Chromium](https://github.com/TuguiDragos/Peel/blob/47e72e825aaaafa2d7cc26364a010e62cfaef47c/Packages/PeelCore/Sources/PeelCore/Apps/WebApp.swift#L12-L25), [приложения Safari и папку их данных](https://github.com/TuguiDragos/Peel/blob/47e72e825aaaafa2d7cc26364a010e62cfaef47c/Packages/PeelCore/Sources/PeelCore/Apps/SafariWebApp.swift#L9-L30), [предупреждает, что браузер может вернуть приложение](https://github.com/TuguiDragos/Peel/blob/47e72e825aaaafa2d7cc26364a010e62cfaef47c/Packages/PeelCore/Sources/PeelCommandLine/Commands/AppCommands.swift#L674-L680).
- [alienator88/Pearcleaner](https://github.com/alienator88/Pearcleaner): [узнаёт приложения Chrome и Safari по Info.plist](https://github.com/alienator88/Pearcleaner/blob/7724df7111bff82ae243301cf701992ef05ecf19/Pearcleaner/Logic/AppInfoFetch.swift#L345-L352), [ищет их файлы только по идентификатору](https://github.com/alienator88/Pearcleaner/blob/7724df7111bff82ae243301cf701992ef05ecf19/Pearcleaner/Logic/AppPathsFetch.swift#L379-L381).

Справки: [Chrome](https://support.google.com/chrome/answer/9658361), [Safari](https://support.apple.com/104996).

## Changelog

### 1.0.0, 2026-12-29

- Выпущено в Lad 0.5.0.

### 0.4.1, 2026-12-29

- Тексты сокращены и переведены на русский и белорусский.

### 0.4.0 - 2026-12-29

- Добавлено: чекбокс «Remove data» у приложений Safari. Раньше данные удалялись всегда.

### 0.3.0 - 2026-12-29

- Добавлено: Quit and Remove закрывает запущенное приложение и убирает его в Корзину.
- Изменено: общие правила раздела «Apps» перенесены в `apps-removal.md`.

### 0.2.1 - 2026-12-29

- Изменено: раздел «Apps you can remove» теперь называется «Apps».
- Удалено: кнопка Exclude у приложений.
- Уточнено: удаление приложений не участвует в автоочистке.

### 0.2.0 - 2026-12-29

- Добавлено: окно предупреждает, что браузер может вернуть приложение.
- Добавлено: вместе с приложением Safari в Корзину уходят его данные.
- Добавлено: Lad узнаёт приложения всех браузеров на Chromium, не только Chrome.
- Решено: удаляем только приложения Safari и браузеров на Chromium.

### 0.1.0 - 2026-12-29

- Добавлено: Remove убирает приложения Chrome и Safari в Корзину.
