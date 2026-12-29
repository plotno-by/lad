---
title: Удаление расширений браузеров
version: 1.0.0
status: done
updated: 2026-12-29
---

# Удаление расширений браузеров

Код: `Sources/BrowserExtensions.swift`, `Sources/Removal.swift`, `Sources/Questions.swift`. Выпущено в Lad 0.5.0.

## Решение

- Удаление расширений никогда не участвует в автоочистке, и кнопки Exclude у них нет. Так решил пользователь.
- Поддерживаем Safari и браузеры на Chromium. Способ удаления и вид окон согласованы с пользователем.
- Chromium: Lad не удаляет файлы сам, а открывает страницу расширения в браузере. Remove там нажимает пользователь.
- Safari: Lad убирает в Корзину программу, внутри которой лежит расширение.

## Почему не удалять папку расширения Chrome

Это первое, что приходит в голову, и так делает Mac Sai. По коду Chromium это ненадёжно:

- Запись о расширении остаётся в настройках профиля, и Chrome продолжает считать его установленным.
- Расширение из Chrome Web Store без файлов Chrome считает повреждённым. При следующих запусках он ставит такие расширения на загрузку заново.
- Синхронизация не узнаёт об удалении. Если расширения нет на Mac, но оно есть в аккаунте, Chrome установит его снова.
- Исправить запись в настройках снаружи тоже нельзя: Chrome на Mac защищает её от чужих изменений.

Кнопка Remove в самом браузере убирает и запись, и файлы, и расширение из аккаунта.

## Фичи

Список:

- Раздел «Browser extensions» показывает расширения Chrome, Edge и Brave из всех профилей и программы с расширениями Safari.
- Расширение из нескольких профилей занимает одну строку.
- Для браузеров на Chromium нужен полный доступ к диску. Без него Lad об этом говорит.

Chromium:

- Remove спрашивает и открывает страницу расширения в новом окне нужного профиля. Удаляет пользователь сам.
- Если расширение стоит в нескольких профилях, окно называет их число, и страница открывается в каждом.
- Окно предупреждает: если включена синхронизация, расширение удалится и на других компьютерах.
- Когда пользователь возвращается в Lad, список проверяется заново.
- Если окно профиля не появилось, Lad ничего не открывает в чужом профиле и говорит, где удалить расширение.
- У служебных расширений браузера и у расширений организации кнопки Remove нет: браузер их вернёт. Lad узнаёт их по полю `location` в настройках профиля.

Safari:

- Remove убирает в Корзину всю программу с расширением, окно об этом предупреждает.
- Данные программы уходят вместе с ней, если не снять чекбокс «Remove data».
- Окно подсказывает, как оставить программу: выключить расширение в настройках Safari.
- Если программа запущена, кнопка Quit and Remove закрывает её и убирает в Корзину. Правила те же, что в [apps-removal.md](apps-removal.md).

## Ограничения

- Расширение Chrome может поставить другая программа, через файл в папке `External Extensions`. После Remove в браузере оно не вернётся.
- Для AppleScript нужно разрешение управлять браузером. Для Chrome Lad уже просит его ради вкладок, для других браузеров оно будет отдельным.
- Safari не удаляет расширение на других устройствах, там это делают отдельно.

## Чего ещё нет

- Других браузеров на Chromium, кроме Chrome, Edge и Brave.
- Блокировщиков контента Safari (`com.apple.Safari.content-blocker`): Lad их не ищет.
- Названий расширений Safari: вместо них Lad показывает название программы.

## Проверено на пробных

Chrome 159, macOS 27.2.1, отдельная папка Chrome и своё расширение. Настоящие расширения пользователя не трогали.

- Chrome: если открыть профиль через `--profile-directory`, его окно встаёт первым. Адрес `chrome://extensions/?id=…`, отправленный в первое окно событием AppleScript, открывает страницу нужного расширения в нужном профиле.
- Chrome: из командной строки этот адрес не открывается, вместо него появляется новая вкладка.
- Код Lad: четыре своих профиля подряд при загруженном процессоре, 6 раз с закрытым Chrome и 4 раза с открытым. Страница открылась все 40 раз.
- Safari: когда Lad убирает программу в Корзину, расширение сразу пропадает из `pluginkit`, то есть и из списка Lad.
- Код Lad: страница открывается в нужном профиле, когда впереди окно другого профиля и когда браузер закрыт. У служебных расширений и расширений организации кнопки нет.

## Не проверено

- Edge, Brave и другие браузеры: на этом Mac их нет.
- Пропадает ли расширение из настроек уже открытого Safari. Проверен только список macOS.
- Вернёт ли Chrome расширение после удаления папки. Для выбранного способа это не нужно: папку Lad не трогает.
- Удаление до конца: пропадает ли строка из списка после Remove в самом Chrome.

## Репозитории

Код открыт и прочитан, но не скопирован.

- [chromium/chromium](https://github.com/chromium/chromium): [запись читается из настроек, наличие папки не проверяется](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/extensions/browser/extension_prefs.cc#L1672-L1694), [расширение без файлов отключается как повреждённое](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/extensions/chrome_content_verifier_delegate.cc#L261-L323), [повреждённое ставится на загрузку заново](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/extensions/installed_loader.cc#L985-L990), [синхронизация ставит то, чего нет на Mac](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/extensions/sync/extension_sync_service.cc#L757-L777), [Remove в браузере удаляет расширение и из аккаунта](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/extensions/sync/extension_sync_service.cc#L889-L918), [защита настроек на Mac](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/prefs/chrome_pref_service_factory.cc#L274-L278), [удалённое расширение от другой программы не возвращается](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/extensions/browser/extension_prefs.cc#L1580-L1587), [командная строка не принимает `chrome://extensions`](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/ui/startup/url_util.cc#L64-L69), [AppleScript принимает](https://github.com/chromium/chromium/blob/8691c496ee18d5aae48236d204a1656b42cd8a12/chrome/browser/ui/cocoa/applescript/apple_event_util.mm#L131-L144).
- [AlexTkDev/MacOSCleaner](https://github.com/AlexTkDev/MacOSCleaner) (GPL-3.0 с запретом продажи, код не брать): основа решения. [Открывает профиль, потом страницу расширения через AppleScript](https://github.com/AlexTkDev/MacOSCleaner/blob/05a6131d1b7007b88820e6deac017b1bf57601a7/MacOSCleaner/Features/Privacy/BrowserExtensionScanner.swift#L688-L757).
- [andrewbakercloudscale/system-sentinel](https://github.com/andrewbakercloudscale/system-sentinel) (MIT): [открывает страницу расширения Chrome так же](https://github.com/andrewbakercloudscale/system-sentinel/blob/ceee7ae3d3dba30b6c561d051b4d5fc129039034/Sources/SystemSentinel/ChromeTabs.swift#L106-L128), но без выбора профиля.
- [iliyami/MacSai](https://github.com/iliyami/MacSai) (BSD-3-Clause): другой путь. [Убирает папку в Корзину при закрытом браузере, расширения организации и Safari не трогает](https://github.com/iliyami/MacSai/blob/8f6b2852b094580e96ccc7394e0117bcc2667cc9/Sources/MacCleanKit/BrowserExtensions.swift#L168-L182). Отсюда можно взять, [как узнать расширения организации](https://github.com/iliyami/MacSai/blob/8f6b2852b094580e96ccc7394e0117bcc2667cc9/Sources/MacCleanKit/BrowserExtensions.swift#L235-L270).
- [fjc1991/cleanos](https://github.com/fjc1991/cleanos) (MIT): [предупреждает, что браузер может вернуть расширение](https://github.com/fjc1991/cleanos/blob/67870d03f7298a4c958c3098705a24f4591f7381/Packages/CleanCore/Sources/CleanCore/Extensions/ExtensionsScanner.swift#L142), [для Safari советует удалить программу](https://github.com/fjc1991/cleanos/blob/67870d03f7298a4c958c3098705a24f4591f7381/Packages/CleanCore/Sources/CleanCore/Extensions/ExtensionsScanner.swift#L182).

Справки: [Chrome, удаление](https://support.google.com/chrome_webstore/answer/2664769), [Chrome, установка другой программой](https://developer.chrome.com/docs/extensions/how-to/distribute/install-extensions), [Safari, удаление](https://support.apple.com/guide/safari/sfri32508/mac), [Safari, другие устройства](https://support.apple.com/102343), [ответы инженеров Apple](https://developer.apple.com/forums/thread/76486).

## Changelog

### 1.0.0, 2026-12-29

- Выпущено в Lad 0.5.0.

### 0.4.3, 2026-12-29

- Тексты сокращены и переведены на русский и белорусский.

### 0.4.2 - 2026-12-29

- Изменено: строка «13 extensions» над списком убрана.

### 0.4.1 - 2026-12-29

- Исправлено: в Chrome иногда открывалась пустая вкладка вместо страницы расширения, а остальные профили не открывались. Новое окно Chrome сначала отвечает ошибкой, и Lad сразу сдавался. Теперь он повторяет, пока не увидит страницу в окне.
- Исправлено: если в одном профиле страница не открылась, остальные всё равно открываются.

### 0.4.0 - 2026-12-29

- Добавлено: чекбокс «Remove data» для программы с расширением Safari.

### 0.3.0 - 2026-12-29

- Добавлено: Quit and Remove для запущенной программы с расширением Safari.

### 0.2.0 - 2026-12-29

- Добавлено: кнопка Remove и окна для Chromium и Safari.
- Добавлено: расширения Edge и Brave.
- Добавлено: если расширение стоит в нескольких профилях, страница открывается в каждом.

### 0.1.2 - 2026-12-29

- Решено: Chromium через страницу расширения в браузере, Safari через удаление всей программы.
- Проверено: страница открывается в нужном профиле Chrome, расширение Safari пропадает вместе с программой.

### 0.1.1 - 2026-12-29

- Решено: расширения не участвуют в автоочистке, кнопки Exclude у них нет.

### 0.1.0 - 2026-12-29

- Добавлено: описание фичи и способ удаления для Chromium и Safari.
- Предположено: поддерживаем только Safari и браузеры на Chromium.
