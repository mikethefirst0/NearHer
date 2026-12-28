# Plan 002: Повреждённая или устаревшая запись дневника не блокирует приложение

> **Executor instructions**: выполняйте по шагам, после каждого шага запускайте
> проверку. При любом условии из «STOP conditions» остановитесь и сообщите.
> В конце обновите строку плана в `plans/README.md`.
>
> **Drift check (run first)**: если план 001 выполнен, запустите
> `git diff --stat <SHA базового коммита>..HEAD -- lib/journal.dart lib/main.dart`.
> При изменениях сверяйте отрывки из «Current state» с живым кодом; при
> расхождении это STOP-условие.

## Status

- **Priority**: P1
- **Effort**: M
- **Risk**: MED (затрагивает чтение пользовательских данных)
- **Depends on**: plans/001-local-git-baseline.md (желательно, для отката)
- **Category**: bug
- **Planned at**: git отсутствует; рабочая копия от 2026-12-25, NearHer Preview 0.33.0

## Why this matters

Весь дневник хранится одной JSON-строкой в SharedPreferences. Чтение строгое:
отсутствие любого из нескольких полей или одна некорректная запись вызывает
исключение, и приложение показывает единственную строку «Не удалось открыть
локальные данные. Они не перезаписаны.» без каких-либо действий. Пользователь
теряет доступ ко всем записям: нет ни повтора, ни выгрузки сырых данных, ни
восстановления из резервной копии, ни предыдущей исправной версии. Такое
возможно после обновления с изменением формата или сбоя записи. После плана
чтение терпимо к отсутствующим настройкам, хранится последняя исправная копия,
а экран ошибки предлагает понятные действия.

## Current state

- `lib/journal.dart` — модель `Journal` и `LocalStore`.
- `lib/main.dart` — запуск приложения и экран ошибки.
- `lib/backup.dart` — `BackupPage({source, restore})`, экран восстановления из
  зашифрованной копии (`lib/backup.dart:98-104`).
- `lib/files.dart` — `shareTextFile(text, name, {mime})` для системного меню отправки.

Хранилище (`lib/journal.dart:264-273`):

```dart
class LocalStore {
  static const key = 'nearher.sandbox.v1';
  final prefs = SharedPreferencesAsync();
  Future<Journal> load() async {
    final s = await prefs.getString(key);
    return s == null ? Journal() : Journal.read(s);
  }

  Future<void> save(Journal j) => prefs.setString(key, jsonEncode(j.json()));
}
```

Строгие присваивания в `Journal.read` (`lib/journal.dart`, номера строк):

```dart
180:    days.addAll(List<String>.from(m['days']));
185:    habits.addAll(List<String>.from(m['habits']));
186:    feelings.addAll(Map<String, String>.from(m['feelings']));
224:    paused = m['paused'];
230:    demo = m['demo'];
231:    theme = m['theme'];
235:    fallback = m['fallback'];
236:    limit = m['limit'];
```

Поля объявлены так: `bool paused = false, demo = false;`,
`String theme = 'Система';`, `int fallback = 28, limit = 6;`. При `null` в JSON
присваивание бросает `TypeError`. Записи дневника читаются через
`record(e.key, ...)`, который бросает `FormatException` при неизвестном
значении `flow`, неверных `pms`, `tags`, `sleepMinutes`: одна плохая запись
останавливает чтение всего дневника.

Запуск (`lib/main.dart:38-56`):

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LocalStore();
  try {
    runApp(NearHerApp(await store.load(), store.save));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Не удалось открыть локальные данные. Они не перезаписаны.',
            ),
          ),
        ),
      ),
    );
  }
}
```

Соглашения проекта:

- Material-виджеты импортируются как
  `import 'package:material_ui/material_ui.dart' hide Text;` плюс
  `import 'lang.dart';` (собственный `Text` переводит строку при показе).
- Исходные строки интерфейса пишутся по-русски. Каждой новой русской строке
  нужен перевод в `tool/l10n/en.json`, затем
  `node tool/l10n/extract.js lib build/l10n-keys.json` и
  `node tool/l10n/build.js` (в выводе должно быть `missing 0`).
- Однострочный `if`, который форматтер переносит, обязан иметь фигурные скобки.
- В тестах платформа по умолчанию android, немоканные каналы бросают
  `MissingPluginException`.
- Строгость `Journal.read` нужна для импорта резервных копий и сводок:
  `lib/backup.dart:58` вызывает `Journal.read` для проверки файла. Эту
  проверку ослаблять нельзя. `Journal.read` также используется для копирования
  журнала в `lib/main.dart:80` и `lib/main.dart:296`; эти вызовы остаются
  строгими.

## Commands you will need

| Purpose | Command | Expected on success |
|---------|---------|---------------------|
| Формат | `dart format lib test` | exit 0 |
| Анализ | `flutter analyze --no-pub` | `No issues found!` |
| Тесты плана | `flutter test --no-pub test/recovery_test.dart` | `All tests passed!` |
| Все тесты | `flutter test --no-pub` | `All tests passed!` (до плана 207) |
| Совместимость | `dart tool/check_v1.dart` | `v1 QR both directions OK; 100 median fixtures OK` |
| Словарь | `node tool/l10n/extract.js lib build/l10n-keys.json; node tool/l10n/build.js` | `missing 0` |

## Scope

**In scope**:
- `lib/journal.dart`
- `lib/main.dart`
- `lib/recovery.dart` (создать)
- `test/recovery_test.dart` (создать)
- `tool/l10n/en.json` (только добавление новых ключей)
- `lib/lang_en.dart` (только через `node tool/l10n/build.js`)
- `lib/handbook.dart` (одна новая подсказка в разделе `HelpSection.backup`)

**Out of scope**:
- `lib/backup.dart` — формат и проверка резервной копии не меняются.
- `lib/snapshot.dart`, `lib/sync*.dart`, `lib/envelope.dart` — протокол обмена.
- Ключ хранилища `nearher.sandbox.v1` и формат JSON `version: 1`.
- Шифрование локального дневника — отдельное решение владельца («шифрование
  опционально, для продвинутых»).

## Git workflow

- Ветка: `advisor/002-resilient-journal-load`.
- Коммиты по шагам, стиль: `fix: tolerant journal settings on load`.
- Не пушить.

## Steps

### Step 1: терпимое чтение настроек в отдельном конструкторе

В `lib/journal.dart` добавьте именованный параметр в `Journal.read`:
`Journal.read(String value, {bool lenient = false})`. Поведение при
`lenient == false` должно остаться побайтно прежним. При `lenient == true`:

- `days`, `excluded`, `habits`, `feelings`: отсутствие ключа или `null`
  трактуется как пустая коллекция; элементы, не проходящие `date(d)`,
  пропускаются.
- Каждая запись `entries` читается в `try`; при `FormatException` или
  `TypeError` запись пропускается, её ключ добавляется в новый список
  `final List<String> skipped = [];` (поле `Journal`, не сериализуется).
- `paused`, `demo`: `m['paused'] == true`, `m['demo'] == true`.
- `theme`: значение из набора `{'Система','Роза','Океан','Тёмная','AMOLED'}`,
  иначе `'Система'`.
- `fallback`: целое в диапазоне 21..45, иначе 28. `limit`: целое 1..12, иначе 6.
  Перед выбором диапазонов найдите в `lib/cycle_profile.dart` фактические
  границы степперов и используйте их; если они иные, берите их.
- `received`: при ошибке `Snapshot.parse` поле обнуляется, а не бросает.
- Условие `m['version'] != 1` по-прежнему бросает `FormatException`.

**Verify**: `flutter analyze --no-pub` → `No issues found!`;
`flutter test --no-pub test/features_test.dart test/sync_test.dart test/import_history_test.dart`
→ `All tests passed!`.

### Step 2: последняя исправная копия

В `LocalStore`:

- добавьте `static const spare = 'nearher.sandbox.v1.bak';`
- `save`: перед записью нового значения прочитайте текущее значение `key`;
  если оно не `null` и успешно проходит строгий `Journal.read`, запишите его в
  `spare`. Затем запишите новое значение в `key`. Чтобы не удваивать работу при
  каждом касании, обновляйте `spare` не чаще одного раза за запуск приложения
  (флаг в экземпляре `LocalStore`).
- `load`: сначала строгое чтение `key`. При исключении попробуйте
  `Journal.read(s, lenient: true)`. Если и оно бросает, попробуйте строгое,
  затем терпимое чтение `spare`. Верните результат вместе с признаком
  источника. Для этого введите `enum LoadSource { fresh, primary, repaired, spare }`
  и метод `Future<(Journal, LoadSource)> open()`; старый `load()` оставьте как
  обёртку `(await open()).$1`, чтобы не ломать вызовы.
- добавьте `Future<String?> raw() => prefs.getString(key);` для выгрузки.
- Если не читается ничего, `open()` бросает `FormatException`.

**Verify**: `flutter analyze --no-pub` → `No issues found!`.

### Step 3: экран восстановления

Создайте `lib/recovery.dart` с виджетом
`RecoveryPage({required this.store, required this.onOpen})`:

- Заголовок «Не удалось открыть записи».
- Текст: «Данные на телефоне не изменены. Выберите, что сделать.»
- Кнопка «Повторить» — снова вызывает `store.open()`.
- Кнопка «Сохранить данные в файл» — `shareTextFile(await store.raw() ?? '', 'nearher-raw-<дата>.json', mime: 'application/json')`.
  Под кнопкой подпись: «Файл не зашифрован. Отправляйте его только себе.»
- Кнопка «Восстановить из резервной копии» — открывает
  `BackupPage(restore: ...)`, где `restore` сохраняет журнал через
  `store.save` и вызывает `onOpen(journal)`.
- Кнопка «Начать заново» — диалог подтверждения с текстом «Текущие записи
  останутся на телефоне, пока вы не сделаете первую отметку.» После
  подтверждения `onOpen(Journal())`. Сама кнопка ничего не удаляет.

В `lib/main.dart` замените блок `catch` на `runApp` небольшого
`StatefulWidget`, который показывает `RecoveryPage`, а после `onOpen`
переключается на `NearHerApp(journal, store.save)`. Оберните его в
`MaterialApp` с `locale`, `supportedLocales` и
`localizationsDelegates: GlobalMaterialLocalizations.delegates`, язык берите
через `resolveEnglish('system')` и присвойте глобальной `english` до `runApp`.

Если `open()` вернул `LoadSource.repaired` или `LoadSource.spare`, запускайте
`NearHerApp` как обычно, но после первого кадра покажите `SnackBar` через
существующий ключ `messenger` (`lib/main.dart:129`, передаётся в
`scaffoldMessengerKey` на строке 390): для `repaired` — «Часть настроек
сброшена к стандартным. Записи на месте.», для `spare` — «Открыта предыдущая
сохранённая версия записей.» Для этого добавьте в `NearHerApp` необязательный
параметр `String? notice`.

**Verify**: `flutter analyze --no-pub` → `No issues found!`.

### Step 4: переводы и подсказка

Добавьте в `lib/handbook.dart`, раздел `HelpSection.backup`, подсказку
«Если записи не открываются» с описанием четырёх кнопок экрана
восстановления. Добавьте английские переводы всех новых русских строк в
`tool/l10n/en.json` (ключ — точная русская строка, значение — перевод).

**Verify**:
`node tool/l10n/extract.js lib build/l10n-keys.json; node tool/l10n/build.js`
→ строка вывода содержит `missing 0` и `hole problems 0`. Затем
`dart format lib` и `flutter analyze --no-pub` → `No issues found!`.

## Test plan

Создайте `test/recovery_test.dart` по образцу `test/english_test.dart`
(структура `test(...)`/`testWidgets(...)`, `Journal()..example(today)`):

1. Строгое чтение по-прежнему бросает на JSON без `paused`.
2. Терпимое чтение того же JSON возвращает журнал с `paused == false`, теми же
   `days` и `entries`.
3. Терпимое чтение с одной записью, где `flow` равно неизвестному значению:
   остальные записи на месте, ключ плохой записи в `skipped`.
4. Терпимое чтение JSON с `version: 2` бросает `FormatException`.
5. `LocalStore.open()` с моком SharedPreferences
   (`SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty()`):
   пустое хранилище → `fresh`; исправное → `primary`; без поля `theme` →
   `repaired`; мусор в `key` и исправная копия в `spare` → `spare`; мусор в
   обоих → `FormatException`.
6. После `save` исправного журнала поверх исправного в `spare` лежит
   предыдущая версия.
7. Виджет: `RecoveryPage` показывает четыре кнопки; «Начать заново» требует
   подтверждения и до подтверждения не вызывает `onOpen`.
8. В английском режиме (`english = true`) на `RecoveryPage` нет кириллицы
   (используйте приём `leftovers` из `test/english_test.dart`).

**Verify**: `flutter test --no-pub test/recovery_test.dart` → `All tests passed!`,
затем `flutter test --no-pub` → `All tests passed!`.

## Done criteria

- [ ] `flutter analyze --no-pub` → `No issues found!`
- [ ] `flutter test --no-pub` → `All tests passed!`, тестов не меньше 215
- [ ] `dart tool/check_v1.dart` → `v1 QR both directions OK; 100 median fixtures OK`
- [ ] `node tool/l10n/build.js` → `missing 0`
- [ ] `rg -n "Они не перезаписаны" lib/main.dart` → нет совпадений
- [ ] `rg -n "lenient: true" lib/backup.dart lib/sync.dart lib/snapshot.dart` → нет совпадений
- [ ] изменены только файлы из «In scope»
- [ ] строка плана в `plans/README.md` обновлена

## STOP conditions

- Отрывки из «Current state» не совпадают с кодом.
- Терпимое чтение требует менять формат JSON или ключ хранилища.
- Существующий тест резервной копии или обмена начинает падать: значит,
  затронута строгая ветка.
- `InMemorySharedPreferencesAsync` недоступен в установленной версии
  `shared_preferences_platform_interface`.
- Проверка шага не проходит дважды после разумной попытки исправления.

## Maintenance notes

- Любое новое обязательное поле `Journal` должно получать значение по
  умолчанию в терпимой ветке; иначе обновление снова заблокирует запуск.
- Рецензенту: убедиться, что резервная копия, сводки и QR по-прежнему
  проверяются строго.
- Отложено: шифрование `spare` и ротация нескольких копий. Сейчас копия такая
  же незашифрованная, как основной дневник, и это соответствует текущему
  описанию в справочнике («Локальный дневник приложение не шифрует»).
