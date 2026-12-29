---
title: Завершение процессов
version: 1.0.0
status: done
updated: 2026-12-29
---

# Завершение процессов

Код: `Sources/ProcessControl.swift`, `Sources/ProcessLists.swift`, `Sources/RowView.swift`, `Sources/Questions.swift`. Выпущено в Lad 0.5.0.

## Решение

- В строке одна кнопка Quit. Force Quit Lad предлагает, только если процесс не закрылся. Так решил пользователь.
- У системных процессов кнопок нет. Activity Monitor открывается одной кнопкой в заголовке списков CPU и RAM. Так решил пользователь.
- Сам Lad силой ничего не завершает.

## Фичи

- Quit просит программу закрыться, как ⌘Q. Программа может спросить про несохранённое. Процессу без окон Lad посылает обычный сигнал завершения.
- Lad ждёт 10 секунд. Если процесс ещё работает, появляется окно с кнопками Cancel и Force Quit.
- Окно предупреждает, что несохранённое пропадёт. Для программы оно ещё советует сначала посмотреть в её окно: возможно, она спрашивает про сохранение.
- Если не помог и Force Quit, Lad советует Activity Monitor.
- Завершённый процесс сразу пропадает из обоих списков, потом списки собираются заново.
- Перед завершением Lad сверяет номер процесса и время его запуска: macOS отдаёт освободившийся номер другому процессу.
- Кнопки нет у процессов macOS, у процессов других пользователей, у Finder, Dock и у самого Lad. У обычных программ Apple, например Activity Monitor, она есть.

## Ограничения

- Процесс без окон (например, Helper) закрывается от Quit сразу и ничего не спрашивает.

## Проверено на пробных

- Программа, которая закрывается сама: пропала сразу.
- Программа, которая отказывается закрываться: через 10 секунд появилось окно, Force Quit её завершил.
- Процесс без окон, который не слушает обычный сигнал: завершён через Force Quit. Проверено до того, как кнопка стала одна.

## Не проверено

- Программа с настоящим несохранённым документом.

## Репозитории

Код не копировали.

- [fr3on/portkill](https://github.com/fr3on/portkill): [сначала обычный сигнал, через 3 секунды предлагает завершить силой отдельной кнопкой](https://github.com/fr3on/portkill/blob/65ee059ff1fe1b52b308a65e1fc4d40833b60d1e/README.md?plain=1#L30). Lad ждёт 10 секунд, чтобы программа успела сохранить файлы.
- [microsoft/ProcexpForMac](https://github.com/microsoft/ProcexpForMac): [сверяет время запуска перед сигналом](https://github.com/microsoft/ProcexpForMac/blob/28449f0d08c6a7941341a5bb24a714b957c79b45/Sources/ProcexpModel/ProcessLifetime.swift#L7-L13), [посылает сигнал](https://github.com/microsoft/ProcexpForMac/blob/28449f0d08c6a7941341a5bb24a714b957c79b45/Sources/ProcexpActions/ProcessActions.swift#L171-L179). У Lad время точнее: до микросекунды, а не до секунды.

Справки: [обычный выход](https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate()), [выход силой](https://developer.apple.com/documentation/appkit/nsrunningapplication/forceterminate()).

## Changelog

### 1.0.0, 2026-12-29

- Выпущено в Lad 0.5.0.

### 0.2.2, 2026-12-29

- CPU, GPU и RAM называются одинаково на всех языках.

### 0.2.1 - 2026-12-29

- Изменено: строки «macOS itself is busy» и «It usually passes by itself» убраны.

### 0.2.0 - 2026-12-29

- Изменено: в строке только Quit, Force Quit предлагается, если процесс не закрылся.
- Изменено: Activity Monitor открывается из заголовков CPU и Memory, у системных процессов справа пусто.

### 0.1.0 - 2026-12-29

- Добавлено: Quit, Force Quit и Activity Monitor в списках CPU и Memory.
