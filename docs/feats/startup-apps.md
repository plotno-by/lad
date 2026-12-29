---
title: Программы при запуске
version: 0.1.1
status: in-progress
updated: 2026-12-29
---

# Программы при запуске

Код: `Sources/StartupItems.swift`, `Sources/BackgroundItems.swift`, `Sources/StartupControl.swift`, `Sources/RowView.swift`. Пока только в Lad New, не выпущено.

## Фичи

Раздел «Startup apps» показывает, что запускается вместе с Mac. Всё, что относится к одной программе, стоит одной строкой с её значком и понятным именем.

- «Open at login»: программы, которые открываются при входе.
- «Work in the background»: службы, которые работают в фоне.
- «Turned off»: уже выключены в настройках macOS.
- «Removed»: убраны через Lad, их можно вернуть.

Число в заголовке раздела считает только то, что действительно запускается.

Кнопки:

- Remove убирает программу из автозапуска. Сама программа остаётся на Mac.
- Turn off стоит у служб внутри программ, например у Monosnap. Файл такой службы лежит в самой программе, поэтому её можно только выключить. В списке macOS она остаётся.
- Restore возвращает программу без вопроса.
- У программ без кнопки изменить запуск можно только в настройках, для этого есть Open settings.
- Перед Remove и Turn off Lad спрашивает и говорит, можно ли будет вернуть программу и нужен ли пароль.

## Как это работает

- Программы при входе Lad читает, удаляет и добавляет через System Events.
- Если самой программы уже нет, как у Loom, её запись удаляется навсегда: вернуть её не из чего.
- Файлы служб Lad не удаляет. Он останавливает службу и переносит файл в свою папку `~/Library/Application Support/<id>/Startup`.
- Службы для всех пользователей хранятся в `/Library/Application Support/<id>/Startup`. Менять там файлы может только администратор, чтобы никто не подменил то, что вернёт Restore. Для них macOS спрашивает пароль.
- Имена, состояние и службы внутри программ Lad берёт из списка macOS `/private/var/db/com.apple.backgroundtaskmanagement`. Для этого нужен полный доступ к диску. Без него Lad показывает остальное и просит доступ.
- Google Updater возвращается, когда обновляются программы Google. Это написано в его строке.
- Пустые файлы Google Keystone ничего не запускают, поэтому их в списке нет.
- Службы Apple не показаны.

## Не проверено

- Remove и Restore служб для всех пользователей с настоящим паролем: команды проверены на пробной папке.
- Остаётся ли служба выключенной после перезагрузки Mac, если её выключили через Turn off.

## Открытые репозитории

- [Pearcleaner](https://github.com/alienator88/Pearcleaner/blob/7724df7111bff82ae243301cf701992ef05ecf19/Pearcleaner/Views/DaemonView.swift): службы и пароль администратора.
- [DumpBTM](https://github.com/objective-see/DumpBTM/blob/19ba38005242afe07ba6e66c29f65663fa9b9917/library/dumpBTM.m): список фоновых программ macOS.
- [Chromium](https://chromium.googlesource.com/chromium/src/+/a9a89e5e6c583daba2948fc46b8155b41d3e9e37/chrome/updater/mac/setup/mac_setup.mm): почему Google Updater возвращается.

## Changelog

### 0.1.1, 2026-12-29

- Строка «10 apps» убрана, Open settings стоит в заголовке раздела.

### 0.1.0, 2026-12-29

- Программы собраны в карточки со значками, одна программа занимает одну строку.
- Появились Remove, Turn off и Restore.
- Строка «See the full list and turn items off in the settings» убрана.
