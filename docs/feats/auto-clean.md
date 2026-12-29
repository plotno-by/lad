---
title: Auto-clean и Clean now
version: 1.0.0
status: done
updated: 2026-12-29
---

# Auto-clean и Clean now

Код: `Sources/CleanParts.swift`, `Sources/CleanQuestion.swift`, `Sources/Clean.swift`. Выпущено в Lad 0.5.0.

## Фичи

Auto-clean:

- При выборе любого варианта, кроме Never, появляется диалог. В нём написано, что будет удаляться: Junk files, Leftovers, Caches. Настроек нет, можно только включить или отменить.
- Project builds автоочистка не трогает.
- После отмены остаётся прежний вариант.
- Leftovers переносятся в Корзину, остальное удаляется сразу.
- Если автоочистка включена раньше, чем появился этот диалог, она не трогает Leftovers, пока он не подтверждён.
- Все варианты списка видны целиком.

Clean now:

- Диалог с чекбоксами и размерами.
- Отмечены: Junk files, Leftovers, Caches.
- Не отмечены: Project builds, Trash, исходники Cargo, зависимости проектов, образы Docker, файлы устройств Xcode, дубликаты.
- Чего нет на этом Mac, то отметить нельзя.
- Поиск дубликатов начинается, когда их отметили.
- Leftovers, файлы устройств и дубликаты переносятся в Корзину. Если отмечена Trash, она очищается последней, вместе с ними.
- У дубликатов остаётся одна копия.

## На что опирались

- [PureMac](https://github.com/momenbasel/PureMac/blob/453a7568f64d0987dfdd44c3d1c945f36fb1800e/PureMac/Views/Components/CleanupReviewSheet.swift): список с размерами перед удалением, Cancel и удаление внизу справа.

## Changelog

### 1.0.0, 2026-12-29

- Выпущено в Lad 0.5.0.

### 0.1.1, 2026-12-29

- Project builds убраны из автоочистки, в Clean now они по умолчанию не отмечены.

### 0.1.0, 2026-12-29

- Диалог при включении автоочистки.
- Чекбоксы в диалоге Clean now.
- Автоочистка и Clean now берут и Leftovers.
