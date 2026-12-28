# Plan 003: Текст пользователя не переводится, а пропущенный перевод останавливает сборку

> **Executor instructions**: выполняйте по шагам, после каждого шага запускайте
> проверку. При любом условии из «STOP conditions» остановитесь и сообщите.
> В конце обновите строку плана в `plans/README.md`.
>
> **Drift check (run first)**: если план 001 выполнен, запустите
> `git diff --stat <SHA базового коммита>..HEAD -- lib/lang.dart lib/lang_core.dart tool/preview.ps1 tool/l10n/build.js`.
> При изменениях сверяйте отрывки из «Current state» с живым кодом; при
> расхождении это STOP-условие.

## Status

- **Priority**: P2
- **Effort**: M
- **Risk**: LOW
- **Depends on**: plans/001-local-git-baseline.md (желательно)
- **Category**: bug
- **Planned at**: git отсутствует; рабочая копия от 2026-12-25, NearHer Preview 0.33.0

## Why this matters

В английском режиме собственный виджет `Text` переводит любую строку, включая
то, что ввёл пользователь. Если метка, привычка или фраза совпадает с ключом
словаря или целиком собирается из ключей через разделители, на экране она
появится по-английски: метка «Сон» станет «Sleep», хотя пользователь написал
её сам. Данные не меняются, но интерфейс показывает не то, что введено.
Вторая часть: ничто не мешает собрать Preview с новой русской строкой без
перевода. Скрипт сборки словаря только печатает счётчик `missing`, а скрипт
`tool/preview.ps1` словарь вообще не проверяет.

## Current state

- `lib/lang.dart` — собственный `Text`, подменяющий Material `Text` во всём приложении.
- `lib/lang_core.dart` — `tr`, словарь, шаблоны.
- `tool/l10n/build.js` — собирает `lib/lang_en.dart` из `tool/l10n/en.json`.
- `tool/preview.ps1` — сборка Preview: анализ, совместимость, тесты, APK.

`lib/lang.dart:40-42`:

```dart
  @override
  Widget build(BuildContext context) => m.Text(
    tr(data),
```

`lib/lang_core.dart:60-63` и `:85-90` (точное совпадение и сборка по разделителям):

```dart
String _translate(String s) {
  final hit = en[s];
  if (hit != null) return hit;
  if (!_cyrillic.hasMatch(s)) return s;
```

```dart
  for (final sep in const ['\n', '   ·   ', ' · ', ', ', ': ', ' – ', ' ']) {
    final parts = s.split(sep);
    if (parts.length < 2) continue;
    final done = parts.map(tr).toList();
    if (!done.any(_cyrillic.hasMatch)) return done.join(sep);
  }
```

Места, где через `Text` выводится текст пользователя:

| Файл:строка | Код | Что это |
|---|---|---|
| `lib/trends.dart:292` | `title: Text(tag),` | метка дня из дневника |
| `lib/diary.dart:701` | `label: Text(tag),` | метки дня и недавние метки пользователя |
| `lib/habits.dart:103` | `title: Text(e.value),` | название привычки из `j.routines` |
| `lib/support_ui.dart:211` | `content: Text(note),` | своя фраза поддержки из `j.notes` |
| `lib/support_ui.dart:309` | `title: Text(note),` | своя фраза поддержки |

Встроенные значения, которые переводить НУЖНО:

- `lib/diary.dart:774` `label: Text(tag)` — фиксированный список готовых меток
  (заканчивается на `'Поездка'`, `lib/diary.dart:771`).
- `lib/planner_ui.dart:267` `title: Text(item)` — константа `essentials` из
  `lib/planning.dart:152`.
- Привычки по умолчанию в `lib/journal.dart:14` (`final Map<String, String> routines = {...}`).

`tool/l10n/build.js:16-17` (нет ненулевого кода выхода):

```js
console.log('entries',n,'missing',missing.length,'stale',stale.length,'hole problems',problems);
if(missing.length)console.log(missing.slice(0,12).map(k=>k.key.slice(0,70)));
```

`tool/preview.ps1` (порядок проверок):

```powershell
  flutter analyze --no-pub
  Check 'analysis'
  dart tool/check_v1.dart
  Check 'v1 compatibility'
  flutter test --no-pub
  Check 'tests'
```

Соглашения проекта:

- Файлы `lib/` импортируют
  `import 'package:material_ui/material_ui.dart' hide Text;` и `import 'lang.dart';`.
  В `lib/lang.dart` Material доступен под префиксом `m`.
- `tool/l10n/seed.js` и каталог `tool/l10n/seed/` запускать нельзя: это
  одноразовая миграция, повторный запуск портит `en.json`.
- `lib/lang_en.dart` руками не правится, только через `node tool/l10n/build.js`.
- В тестах язык принудительно русский (`test/flutter_test_config.dart`);
  английский включается присваиванием `english = true` с возвратом в
  `addTearDown`, как в `test/english_test.dart`.

## Commands you will need

| Purpose | Command | Expected on success |
|---------|---------|---------------------|
| Формат | `dart format lib test` | exit 0 |
| Анализ | `flutter analyze --no-pub` | `No issues found!` |
| Тесты плана | `flutter test --no-pub test/english_test.dart` | `All tests passed!` |
| Все тесты | `flutter test --no-pub` | `All tests passed!` |
| Словарь | `node tool/l10n/extract.js lib build/l10n-keys.json; node tool/l10n/build.js` | `missing 0`, `hole problems 0`, код выхода 0 |

## Scope

**In scope**:
- `lib/lang.dart` (новый виджет `Plain`)
- `lib/trends.dart`, `lib/diary.dart`, `lib/habits.dart`, `lib/support_ui.dart` (только перечисленные строки)
- `lib/journal.dart` (только вынос названий привычек по умолчанию в константу, если их там нет отдельно)
- `tool/l10n/build.js` (код выхода)
- `tool/preview.ps1` (два новых шага проверки)
- `test/english_test.dart` (новые тесты)

**Out of scope**:
- `lib/lang_core.dart` — алгоритм перевода не менять.
- `tool/l10n/en.json` — переводы не трогать, кроме случая, когда шаг 4 найдёт пропуски.
- `tool/l10n/seed.js`, `tool/l10n/seed/`, `tool/l10n/wrap.js` — не запускать.
- Подписи `semanticsLabel`, `tooltip`, `labelText`, где текст пользователя не используется.
- Экспортируемые файлы (отчёт, резервная копия): они строятся не через `Text`.

## Git workflow

- Ветка: `advisor/003-user-text-stays-untranslated`.
- Коммиты: `fix: keep user text as typed in English mode`, `chore: fail build on missing translations`.
- Не пушить.

## Steps

### Step 1: виджет без перевода

В `lib/lang.dart` добавьте рядом с `Text`:

```dart
/// Text typed by the user: shown exactly as stored, never translated.
class Plain extends StatelessWidget {
  const Plain(this.data, {super.key, this.style, this.maxLines, this.overflow});
  final String data;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  @override
  Widget build(BuildContext context) =>
      m.Text(data, style: style, maxLines: maxLines, overflow: overflow);
}
```

Добавьте функцию `String own(String value, Iterable<String> builtIn) =>
builtIn.contains(value) ? tr(value) : value;` для значений, которые могут быть
и встроенными, и пользовательскими.

**Verify**: `flutter analyze --no-pub` → `No issues found!`.

### Step 2: заменить вывод пользовательского текста

- `lib/support_ui.dart:211` и `:309`: `Text(note)` → `Plain(note)`.
- `lib/trends.dart:292` и `lib/diary.dart:701`: метка может быть готовой
  (из списка у `lib/diary.dart:774`) или своей. Вынесите этот список в
  именованную константу верхнего уровня `presetTags` в `lib/diary.dart`
  (сейчас это литерал внутри `for`) и выводите `Plain(own(tag, presetTags))`.
- `lib/habits.dart:103`: название привычки. Найдите в `lib/journal.dart:14`
  начальные значения `routines`, вынесите их названия в константу
  `defaultRoutines` (тип `Set<String>` из значений карты) и выводите
  `Plain(own(e.value, defaultRoutines))`.
- `lib/diary.dart:774` и `lib/planner_ui.dart:267` не менять.

Затем выполните
`rg -n "Text\((tag|note|e\.value|name|item|text|label)\)" lib --glob "!lang*.dart"`
и для каждого оставшегося совпадения определите источник значения. Если это
поле `Journal`, заполняемое из `TextField`, замените на `Plain(...)` и
допишите файл в отчёт. Если источник — константа в коде, оставьте `Text`.
Известные совпадения с константами: `lib/benchmarks.dart:86`,
`lib/cycle_profile.dart:32`, `lib/idea_library.dart:156,307`,
`lib/planner_ui.dart:313`. Совпадения, которые нужно проверить отдельно:
`lib/care.dart:268,370`, `lib/discoveries.dart:185`,
`lib/preferences.dart:140,206,223,541`, `lib/transfer.dart:393`,
`lib/diary.dart:281,620,660`.

**Verify**: `flutter analyze --no-pub` → `No issues found!`;
`flutter test --no-pub` → `All tests passed!`.

### Step 3: сборка словаря падает при пропусках

В конец `tool/l10n/build.js` добавьте:

```js
if(missing.length||problems)process.exit(1);
```

**Verify**:
`node tool/l10n/extract.js lib build/l10n-keys.json; node tool/l10n/build.js; $LASTEXITCODE`
→ в выводе `missing 0`, `hole problems 0`, последняя строка `0`.

### Step 4: проверка в скрипте Preview

В `tool/preview.ps1` после блока `flutter analyze` / `Check 'analysis'` вставьте:

```powershell
  node tool/l10n/extract.js lib build/l10n-keys.json
  Check 'l10n extract'
  node tool/l10n/build.js
  Check 'l10n dictionary'
```

Сам `tool/preview.ps1` в рамках плана НЕ запускайте: он собирает APK и
рассчитан на подключённый телефон.

**Verify**: `rg -n "l10n dictionary" tool/preview.ps1` → одно совпадение.
`git diff --stat -- lib/lang_en.dart` → без изменений (словарь не поменялся).

## Test plan

Добавьте в `test/english_test.dart` (образец структуры — существующие тесты
этого файла, функция `leftovers`):

1. `english = true`; виджет `Plain('Сон')` показывает текст `Сон`, а
   `Text('Сон')` показывает перевод (если ключ `Сон` есть в словаре; если
   нет, возьмите любой однословный ключ из `tool/l10n/en.json`).
2. `own('Поездка', presetTags)` возвращает перевод, `own('Моя метка', presetTags)`
   возвращает строку без изменений.
3. Виджет-тест: журнал со своей фразой поддержки, совпадающей с ключом
   словаря; на экране поддержки в английском режиме фраза отображается
   по-русски.
4. Виджет-тест: привычка по умолчанию в английском режиме переведена, своя
   привычка с русским названием показана как введена.

**Verify**: `flutter test --no-pub test/english_test.dart` → `All tests passed!`,
тестов в файле не меньше 10.

## Done criteria

- [ ] `flutter analyze --no-pub` → `No issues found!`
- [ ] `flutter test --no-pub` → `All tests passed!`
- [ ] `node tool/l10n/build.js` → `missing 0`, код выхода 0
- [ ] `rg -n "Text\(note\)" lib/support_ui.dart` → нет совпадений
- [ ] `rg -n "process.exit\(1\)" tool/l10n/build.js` → одно совпадение
- [ ] `rg -n "l10n dictionary" tool/preview.ps1` → одно совпадение
- [ ] изменены только файлы из «In scope» плюс файлы, найденные на шаге 2 и перечисленные в отчёте
- [ ] строка плана в `plans/README.md` обновлена

## STOP conditions

- Отрывки из «Current state» не совпадают с кодом.
- `node tool/l10n/build.js` после шага 3 сообщает `missing` больше нуля до
  любых ваших правок строк: значит, словарь уже отстал, сообщите список.
- Повторное извлечение меняет `lib/lang_en.dart` без изменения русских строк.
- Для исправления требуется менять `lib/lang_core.dart`.

## Maintenance notes

- Правило на будущее: всё, что пришло из `TextField` или импорта, выводится
  через `Plain`; строки из кода выводятся через `Text`.
- Рецензенту: проверить, что готовые метки и привычки по умолчанию остались
  переведёнными в английском режиме.
- Отложено: производительность `tr` (кэш очищается целиком при 4000 записей,
  `lib/lang_core.dart:98`; для каждой новой строки перебираются все шаблоны).
  Замеров нет, поэтому не входит в план.
