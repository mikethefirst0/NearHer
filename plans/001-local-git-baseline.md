# Plan 001: Рабочая копия NearHer находится под локальным git без отправки наружу

> **Executor instructions**: выполняйте по шагам, после каждого шага запускайте
> проверку и сверяйте результат. При любом условии из раздела «STOP conditions»
> остановитесь и сообщите, не импровизируйте. В конце обновите строку плана в
> `plans/README.md`.
>
> **Drift check (run first)**: `Test-Path .git` в `C:\src\nearher-flutter`.
> Если вернулось `True`, репозиторий уже создан: это STOP-условие.

## Status

- **Priority**: P1
- **Effort**: S
- **Risk**: LOW
- **Depends on**: none
- **Category**: dx
- **Planned at**: git отсутствует; рабочая копия от 2026-12-25, NearHer Preview 0.33.0

## Why this matters

В `C:\src\nearher-flutter` нет каталога `.git`: `git status` отвечает
`fatal: not a git repository`. Каждая сборка Preview меняет десятки файлов
(0.33 одним скриптом переписала импорты почти во всех файлах `lib/`), а
откатиться можно только к ручной копии словаря в `build/l10n-backup`. Одна неудачная массовая правка способна
безвозвратно испортить исходники. Локальная история даёт откат, сравнение и
работающий «drift check» для остальных планов. Отправка на GitHub владельцем
проекта запрещена до отдельного решения, поэтому репозиторий только локальный.

## Current state

- `C:\src\nearher-flutter\.gitignore` существует и уже исключает `/build/`,
  `.dart_tool/`, `*.apk`, `*.aab`, `*.zip`, `*.keystore`, `*.jks`, `*.pem`,
  `*.p12`, `.env`, `.env.*`, `google-services.json`, `.idea/`, `*.iml`.
- `.gitignore` НЕ исключает `docs/HANDOFF.md` и `docs/RELEASE.md`. Владелец
  запретил отправлять эти файлы, служебные журналы и локальные пути наружу.
- Каталоги верхнего уровня: `android`, `lib`, `test`, `tool`, `docs`, `plans`,
  `web`, `windows`, `build` (игнорируется).
- Среда: Windows PowerShell 5.1, git есть в PATH.

## Commands you will need

| Purpose | Command | Expected on success |
|---------|---------|---------------------|
| Анализ | `flutter analyze --no-pub` | `No issues found!` |
| Тесты | `flutter test --no-pub` | `All tests passed!` |
| Состояние | `git status --short` | список файлов, без ошибки |

## Scope

**In scope**:
- создание `.git` в `C:\src\nearher-flutter`
- `.git/info/exclude` (локальные исключения)

**Out of scope** (не трогать):
- `.gitignore` — общий файл, менять не нужно.
- Любые файлы в `lib/`, `android/`, `test/`, `tool/`, `docs/`.
- `git remote add`, `git push`, `gh repo ...` — запрещено. Публикация не входит в план.
- `C:\src\cycle-pair` и `C:\src\losing-weight` — чужие каталоги.

## Git workflow

- Ветка по умолчанию: `main`.
- Один начальный коммит: `chore: baseline of NearHer Preview 0.33.0`.
- Не добавлять remote, не пушить.

## Steps

### Step 1: создать репозиторий

В `C:\src\nearher-flutter` выполните `git init -b main`.

**Verify**: `Test-Path .git` → `True`; `git remote` → пустой вывод.

### Step 2: локально исключить служебные документы

Добавьте в `.git/info/exclude` две строки:

```
docs/HANDOFF.md
docs/RELEASE.md
```

**Verify**: `git check-ignore docs/HANDOFF.md docs/RELEASE.md` → печатает оба пути.

### Step 3: проверить, что в индекс не попадут секреты и артефакты

Выполните `git add -A --dry-run | Select-String 'build/|\.apk|\.jks|\.keystore|key\.properties|local\.properties|HANDOFF|RELEASE|\.env'`.

**Verify**: вывод пустой. Если найден `android/key.properties`,
`android/local.properties` или иной файл с ключами или локальными путями,
добавьте его путь в `.git/info/exclude` и повторите проверку. Содержимое таких
файлов не выводите и не копируйте.

### Step 4: начальный коммит

`git add -A`, затем
`git -c user.name="NearHer local" -c user.email="local@invalid" commit -m "chore: baseline of NearHer Preview 0.33.0"`.

**Verify**: `git log --oneline` → одна строка; `git status --short` → пусто.

## Test plan

Код не меняется. Достаточно `flutter analyze --no-pub` → `No issues found!`.

## Done criteria

- [ ] `Test-Path .git` → `True`
- [ ] `git remote` → пустой вывод
- [ ] `git log --oneline | Measure-Object -Line` → 1
- [ ] `git ls-files | Select-String 'HANDOFF|RELEASE|\.apk$|\.jks$|key\.properties'` → пусто
- [ ] `git status --short` → пусто
- [ ] строка плана в `plans/README.md` обновлена

## STOP conditions

- `.git` уже существует.
- На шаге 3 найден файл с ключами, который нельзя однозначно исключить.
- Любая команда требует сети или учётных данных.

## Maintenance notes

- Перед каждой следующей сборкой Preview делайте коммит: `feat: preview 0.NN`.
- Если владелец позже разрешит публикацию, сначала перенесите исключения
  `docs/HANDOFF.md` и `docs/RELEASE.md` в `.gitignore` и проверьте историю на
  локальные пути.
- Остальные планы используют `git diff --stat <SHA>..HEAD` как drift check;
  после этого плана подставляйте SHA начального коммита.
