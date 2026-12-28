# Plan 004: Напоминание перед месячными работает несколько циклов без открытия приложения

> **Executor instructions**: выполняйте по шагам, после каждого шага запускайте
> проверку. При любом условии из «STOP conditions» остановитесь и сообщите.
> В конце обновите строку плана в `plans/README.md`.
>
> **Drift check (run first)**: если план 001 выполнен, запустите
> `git diff --stat <SHA базового коммита>..HEAD -- lib/main.dart lib/cycle.dart android/app/src/main/kotlin/dev/nearher/app/Daily.kt android/app/src/main/kotlin/dev/nearher/app/MainActivity.kt test/reminder_test.dart`.
> При изменениях сверяйте отрывки из «Current state» с живым кодом; при
> расхождении это STOP-условие.

## Status

- **Priority**: P2
- **Effort**: M
- **Risk**: MED (Kotlin-часть нельзя проверить автотестом; доставка на телефоне не проверяется в рамках плана)
- **Depends on**: plans/001-local-git-baseline.md (желательно)
- **Category**: bug
- **Planned at**: git отсутствует; рабочая копия от 2026-12-25, NearHer Preview 0.33.0

## Why this matters

Приложение передаёт в Android одну дату прогноза и только пока оно открыто.
Android ставит один будильник за 1–3 дня до этой даты. После срабатывания или
после того, как дата прошла, следующая дата не появляется, пока пользователь
сам не откроет приложение. Тот, кто включил напоминание и заходит редко,
получит его один раз и больше никогда: напоминание перестаёт работать именно
тогда, когда нужно. После плана приложение передаёт несколько ближайших дат по
прогнозу, а Android после каждого срабатывания ставит будильник на следующую.

## Current state

- `lib/main.dart` — `pushForecast()` отправляет дату в канал `nearher/day`.
- `lib/cycle.dart` — `Rhythm` считает `average` и `next`.
- `android/app/src/main/kotlin/dev/nearher/app/Daily.kt` — `Daily.plan()` ставит будильник.
- `android/app/src/main/kotlin/dev/nearher/app/MainActivity.kt` — обработчик метода `forecast`.
- `test/reminder_test.dart` — тесты переключателя и отправки даты.

`lib/main.dart:183-196`:

```dart
  // Android keeps only the forecast date for the optional neutral reminder.
  Future<void> pushForecast() async {
    if (!androidDevice || trial) return;
    final next = j.partner == false ? j.rhythm(today).next : null;
    final value = next == null ? null : iso(next);
    if (value == forecastSent) return;
    forecastSent = value;
    try {
      await const MethodChannel('nearher/day')
          .invokeMethod<void>('forecast', value);
    } catch (_) {
      forecastSent = '';
    }
  }
```

`lib/cycle.dart:155-157`:

```dart
  DateTime? get next => paused || average == null
      ? null
      : periods.first.start.add(Duration(days: average!));
```

`Daily.kt:47-65`:

```kotlin
    // One neutral reminder 1-3 days before the forecast date pushed by the app.
    fun plan(c:Context) {
        val alarms=c.getSystemService(AlarmManager::class.java)
        val pi=PendingIntent.getBroadcast(c,43,Intent(c,DailyReceiver::class.java).setAction(soon),PendingIntent.FLAG_IMMUTABLE)
        alarms.cancel(pi)
        val lead=store(c).getInt("lead",-1)
        val parts=store(c).getString("next",null)?.split("-")?.mapNotNull { it.toIntOrNull() }
        if(lead !in 1..3 || parts==null || parts.size!=3) return
        val m=minute(c).let { if(it in 0..1439) it else 540 }
        val at=Calendar.getInstance().apply {
            clear()
            set(parts[0],parts[1]-1,parts[2],m/60,m%60,0)
            add(Calendar.DATE,-lead)
        }
        if(at.timeInMillis<=System.currentTimeMillis()) return
        if(Build.VERSION.SDK_INT>=26) c.getSystemService(NotificationManager::class.java)
            .createNotificationChannel(NotificationChannel(channel,say(c,"Мой день","My day"),NotificationManager.IMPORTANCE_DEFAULT))
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at.timeInMillis,pi)
    }
```

`DailyReceiver.onReceive` (`Daily.kt:69-71`) в начале каждого вызова выполняет
`Daily.schedule(c)`, который вызывает `plan(c)`. Приёмник зарегистрирован на
`BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`, `TIME_SET`, `TIMEZONE_CHANGED`
(`AndroidManifest.xml:12-19`), то есть повторная постановка после
перезагрузки уже есть. Не хватает только следующих дат.

`MainActivity.kt:134-141`:

```kotlin
                "forecast" -> {
                    val d=call.arguments as? String
                    if(d!=null && !Regex("\\d{4}-\\d{2}-\\d{2}").matches(d)) result.error("range","date",null)
                    else {
                        Daily.store(this).edit().putString("next",d).apply()
                        Daily.plan(this)
                        result.success(null)
                    }
```

Существующий тест (`test/reminder_test.dart:91-116`) называется
`Only the forecast date reaches Android, and only for the owner` и проверяет
`expect(sent, [first]);`, где `first = iso(j.rhythm(today).next!)`, а также
что в отправленном нет текста заметки (`'private'`).

Соглашения проекта:

- Kotlin в этом проекте пишется компактно, без пробелов вокруг `=` и после
  запятых; сохраняйте стиль файла.
- Текст уведомления нейтральный и не меняется: «Скоро дата по прогнозу.
  Загляните в календарь.» Видимость `VISIBILITY_SECRET` сохраняется.
- В Android уходят только даты. Заметки, симптомы и любые другие поля
  дневника передавать нельзя.
- Партнёрский режим (`j.partner != false`) дат не отправляет.

## Commands you will need

| Purpose | Command | Expected on success |
|---------|---------|---------------------|
| Формат | `dart format lib test` | exit 0 |
| Анализ | `flutter analyze --no-pub` | `No issues found!` |
| Тесты плана | `flutter test --no-pub test/reminder_test.dart` | `All tests passed!` |
| Все тесты | `flutter test --no-pub` | `All tests passed!` |
| Компиляция Kotlin | `$env:NEARHER_PREVIEW_BUILD='1'; flutter build apk --release --split-per-abi --target-platform android-arm64 --no-pub --build-number=34 --build-name=0.34.0` | строка `Built build\app\outputs\flutter-apk\app-arm64-v8a-release.apk` |

## Scope

**In scope**:
- `lib/cycle.dart` (новый геттер `upcoming`)
- `lib/main.dart` (только `pushForecast` и комментарий над ним)
- `android/app/src/main/kotlin/dev/nearher/app/Daily.kt` (только `plan`)
- `android/app/src/main/kotlin/dev/nearher/app/MainActivity.kt` (только ветка `"forecast"`)
- `test/reminder_test.dart`
- `lib/handbook.dart` (уточнение одной подсказки о напоминании)
- `tool/l10n/en.json`, `lib/lang_en.dart` (через `node tool/l10n/build.js`), если меняется русская строка

**Out of scope**:
- Точные будильники (`SCHEDULE_EXACT_ALARM`, `setExactAndAllowWhileIdle`): новое разрешение не добавлять.
- Ежедневное напоминание «Мой день» (`Daily.schedule`, код запроса 42).
- Текст уведомления и канал `daily_v1`.
- Установка APK на телефон, включение напоминаний, изменение настроек на устройстве.
- `android/app/src/main/AndroidManifest.xml`.

## Git workflow

- Ветка: `advisor/004-reminder-survives-several-cycles`.
- Коммиты: `fix: send several forecast dates for the period reminder`.
- Не пушить.

## Steps

### Step 1: список ближайших дат в Dart

В `lib/cycle.dart`, класс `Rhythm`, рядом с `next` добавьте:

```dart
  /// Forecast starts for the next cycles, extrapolated by the average length.
  List<DateTime> upcoming([int count = 6]) => next == null
      ? const []
      : [
          for (var i = 0; i < count; i++)
            next!.add(Duration(days: average! * i)),
        ];
```

Убедитесь, что `periods.first.start` — гражданская дата без времени (как в
остальном файле); если в проекте для сдвига дат используется отдельная
функция, устойчивая к переходу на летнее время, используйте её вместо
`add(Duration(days: ...))`.

**Verify**: `flutter analyze --no-pub` → `No issues found!`.

### Step 2: отправка списка

В `lib/main.dart`, `pushForecast`: вместо одной даты формируйте строку из дат
`j.rhythm(today).upcoming()` через запятую (`dates.map(iso).join(',')`), а при
пустом списке отправляйте `null`. Тип аргумента канала остаётся `String?`.
Сравнение с `forecastSent` и обработка ошибок остаются как есть. Обновите
комментарий: `// Android keeps only forecast dates for the optional neutral reminder.`

**Verify**: `flutter analyze --no-pub` → `No issues found!`.

### Step 3: приём списка в Kotlin

`MainActivity.kt`, ветка `"forecast"`: замените шаблон проверки на
`Regex("\\d{4}-\\d{2}-\\d{2}(,\\d{4}-\\d{2}-\\d{2}){0,11}")`. Ключ хранения
`next` не меняется: старое значение с одной датой остаётся допустимым.

`Daily.kt`, `plan`: вместо разбора одной даты пройдите по
`store(c).getString("next",null)?.split(",")`. Для каждого элемента вычислите
`at` тем же способом, что сейчас (год, месяц, день, минута `m`, минус `lead`
дней). Возьмите первый `at`, у которого `timeInMillis` больше
`System.currentTimeMillis()`, и поставьте будильник на него. Если такого нет
или элемент не разбирается на три числа, поведение прежнее: `return` без
будильника. Обновите комментарий над функцией:
`// One neutral reminder 1-3 days before the nearest forecast date pushed by the app.`

После срабатывания `DailyReceiver` уже вызывает `Daily.schedule(c)`, а тот
`plan(c)`: следующий будильник встанет сам. Больше ничего в приёмнике менять
не нужно.

**Verify**: команда «Компиляция Kotlin» из таблицы завершается строкой
`Built build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`. APK не
устанавливать.

### Step 4: справочник

В `lib/handbook.dart` найдите подсказку о напоминании перед месячными
(строка 161, начинается с «Настройки → Вид → «Напомнить перед месячными».»;
поиск: `rg -n "Напомнить перед месячными" lib/handbook.dart`) и добавьте в
конец этой строки одно предложение:
«Напоминание продолжит приходить по расчётным датам и без открытия
приложения, но точнее всего оно после новой отметки.» Добавьте перевод в
`tool/l10n/en.json` и пересоберите словарь.

**Verify**:
`node tool/l10n/extract.js lib build/l10n-keys.json; node tool/l10n/build.js`
→ `missing 0`, `hole problems 0`.

## Test plan

В `test/reminder_test.dart`:

1. Обновите существующий тест: вместо `expect(sent, [first]);` проверяйте, что
   отправленная строка начинается с `first`, содержит 6 дат через запятую и
   соответствует `^\d{4}-\d{2}-\d{2}(,\d{4}-\d{2}-\d{2}){5}$`. Проверка
   отсутствия `'private'` остаётся. Переименуйте тест в
   `Only forecast dates reach Android, and only for the owner`.
2. Новый модульный тест `Rhythm.upcoming`: для отметок с интервалом 28 дней
   шесть дат идут с шагом `average` дней, первая равна `next`.
3. Новый модульный тест: при `paused: true` и при пустом списке отметок
   `upcoming()` пуст, а в канал уходит `null`. (При одном периоде `average`
   равен `fallback`, `lib/cycle.dart:142`, поэтому список там не пуст.)
4. Существующие проверки ниже строки 116 того же теста (журнал на паузе
   отправляет `[null]`, строка 127; партнёрский режим, с строки 130) должны
   проходить без изменений.

**Verify**: `flutter test --no-pub test/reminder_test.dart` → `All tests passed!`;
`flutter test --no-pub` → `All tests passed!`.

## Done criteria

- [ ] `flutter analyze --no-pub` → `No issues found!`
- [ ] `flutter test --no-pub` → `All tests passed!`
- [ ] сборка APK из таблицы команд проходит
- [ ] `rg -n "split\(\",\"\)" android/app/src/main/kotlin/dev/nearher/app/Daily.kt` → одно совпадение
- [ ] `rg -n "SCHEDULE_EXACT_ALARM" android` → нет совпадений
- [ ] `node tool/l10n/build.js` → `missing 0`
- [ ] изменены только файлы из «In scope»
- [ ] строка плана в `plans/README.md` обновлена, в ней указано: «доставка на телефоне не проверена»

## STOP conditions

- Отрывки из «Current state» не совпадают с кодом.
- Для решения требуется новое разрешение Android или изменение манифеста.
- Сборка APK падает по причине, не связанной с изменёнными строками Kotlin.
- Требуется что-либо включать или менять на телефоне.

## Maintenance notes

- Даты после первой — экстраполяция по среднему. Если цикл сместился, они
  устаревают до следующего открытия приложения; текст уведомления нейтральный,
  поэтому ошибка на несколько дней не раскрывает и не утверждает лишнего.
- Доставку нужно один раз проверить вручную на телефоне владельца: включить
  напоминание, дождаться уведомления, не открывать приложение до следующей
  расчётной даты. В рамках плана это не делается.
- Рецензенту: убедиться, что в `SharedPreferences` Android по-прежнему
  попадают только даты.
- Отложено: добавочное напоминание «в день прогноза», как в исходном
  приложении (три уведомления). Это отдельное продуктовое решение.
