<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>Дайте своему ИИ-агенту для кода карту вашего Flutter-приложения.</b><br>
  Экраны, навигация, состояние, API-вызовы и хранилище — каждый факт с файлом и строкой, которые его подтверждают.
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <b>Русский</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> Это перевод [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md). При расхождениях верна английская версия.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="версия на pub"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="баллы pub"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="Агент спрашивает, как пользователь попадает с Home в Puzzle history в приложении Lichess, и инструмент navigation_graph отвечает двумя шагами: из HomeTabScreen в UserOrProfileScreen в following_carousel.dart, строка 84, а затем в PuzzleHistoryScreen в user_activity.dart, строка 159, только когда entry.puzzles не равно null." width="760">
</p>

<p align="center">Путь, файлы и строки — настоящий ответ инструмента для <a href="https://github.com/lichess-org/mobile">приложения Lichess</a> с открытым исходным кодом (543 файла, 100 экранов).</p>

В вашем Flutter-проекте:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Нужен Dart 3.11 или новее. Инструмент читает ваш код, не запуская, не собирая и не изменяя его, и не делает сетевых запросов.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">Попробовать демо</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">Документация</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">Расскажите, что пропущено</a></b>
</p>

## О чём может спросить ваш агент

| Вопрос | Инструмент |
| --- | --- |
| Как пользователь попадает с этого экрана на тот? | `navigation_graph` |
| До какого экрана, состояния и запроса доходит эта кнопка? | `trace_links` |
| Какие файлы и экраны используют этот файл? | `impact_of_file` |
| Что находится в этом файле? | `find_by_file` |
| Где этот эндпоинт, ключ хранилища или экран? | `search_map` |
| Что сканеру не удалось определить? | `list_gaps` |
| Покажи строки, на которых основан этот ответ. | `get_evidence` |

Всего 15 инструментов. Они читают проект и никогда не редактируют ваш код. Сервер сканирует проект при первом обращении, помечает ответы как `stale`, если файлы изменились после сканирования, и перечисляет то, что не смог определить, вместо того чтобы гадать.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="Схема работы stdio MCP-сервера flutter_atlas с 15 инструментами для 7 ИИ-редакторов кода: 10 инструментов запросов, 2 инструмента диагностики и проверки и 3 локальных инструмента обслуживания" width="840">
</p>

Работает с Claude Code, Codex, Cursor, VS Code с Copilot, Gemini CLI, Antigravity и OpenCode. Настройки для каждого — в [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). Папка плагина — `ai/`.

## Та же карта для вас

`flutter_atlas scan --open` записывает один офлайн-файл HTML. `flutter_atlas serve` открывает его по адресу `http://127.0.0.1:4040` и перезагружает при изменении кода. Добавьте `.flutter_atlas/` в свой `.gitignore`.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="Офлайн-отчёт в HTML по Lichess Mobile с переходами по дашборду, карте приложения, обозревателю API, текстам, диаграммам и замечаниям о здоровье кода" width="760">
</p>

Нажмите на любой скриншот, чтобы открыть этот раздел в демо.

### Дашборд, карта приложения и пути пользователя

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Обзорный дашборд с KPI-метриками, разбивкой по фичам с поиском и сводкой о здоровье кода для Lichess Mobile" width="100%"></a><br><b>Обзорный дашборд</b><br>KPI, карточки фич с поиском, сводка о здоровье кода и быстрые переходы с доказательствами <code>file:line</code>.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="Карта приложения от начала до конца по категориям в режиме колонок, показывающая фичи, значки маршрутов, связи и панель сводки" width="100%"></a><br><b>Карта приложения по категориям (начало &rarr; конец)</b><br>Переключайтесь между режимами графа, колонок и списка. Изучайте точки входа, несвязанные фичи и зависимости в коде.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="Вайрфреймы пути пользователя в E-Commerce Shop с выбранным User Profile, показывающие условия и построенный по коду вайрфрейм" width="100%"></a><br><b>Путь пользователя &amp; вайрфреймы экранов</b><br>Построенные по коду вайрфреймы с условиями переходов (<code>if state is UserLogged</code>), входящими связями и управлением трассировкой.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="Диаграмма последовательности действий, показывающая путь нажатия от виджета к Riverpod-контроллеру, репозиторию и POST-вызову API" width="100%"></a><br><b>Действия &amp; последовательности вызовов</b><br>Прослеживайте нажатия кнопок: виджет &rarr; держатель состояния &rarr; репозиторий &rarr; вызов HTTP или хранилища — на встроенных диаграммах последовательности.</td>
  </tr>
</table>

### Обозреватель Swagger API, состояние, хранилище и тексты

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Обозреватель API в стиле Swagger, показывающий эндпоинты, заголовки, query-параметры, DTO-схемы и примеры JSON" width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>Вызовы REST, WS, Firestore &amp; Supabase, имена полей из <code>@JsonKey</code>, DTO-модели, примеры JSON &amp; экспорт в OpenAPI.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="Раздел управления состоянием, где методы Riverpod Notifier из PuzzleController сопоставлены с изменениями через state.copyWith" width="100%"></a><br><b>Инспектор управления состоянием</b><br>Riverpod, Bloc, Cubit, Signals, Hooks, Redux &amp; другие &mdash; методы сопоставлены с изменениями состояния, а состояния ошибок выделены.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="Таблица хранилища и моделей с ключами SharedPreferences и базы данных и точными местами чтения и записи" width="100%"></a><br><b>Хранилище &amp; ключи данных</b><br>Проверяйте места чтения, записи и удаления в SharedPreferences, SecureStorage, Hive, Drift, sqflite, Isar, ObjectBox &amp; HydratedBloc.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="Студия текстов для RTL и LTR, где сравниваются локализованные ключи и зашитые в код строки" width="100%"></a><br><b>Студия текстов (RTL/LTR)</b><br>Ключи ARB, Slang, <code>easy_localization</code> (YAML/CSV) &amp; GetX рядом с зашитыми в код UI-текстами, с копированием ключей &amp; фильтрами.</td>
  </tr>
</table>

### Встроенные инженерные диаграммы и точные правила здоровья кода

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="Встроенные инженерные диаграммы, показывающие граф навигации со встроенной панелью подробностей" width="100%"></a><br><b>8 встроенных инженерных диаграмм</b><br>Контекст, слои, матрица, классы, горячие точки, навигация, последовательность &amp; состояние &mdash; изучайте, не теряя нить.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="Раздел замечаний о здоровье кода с 35 статическими правилами, фильтрами по серьёзности и ссылками на доказательства" width="100%"></a><br><b>35 правил здоровья кода &amp; SARIF 2.1.0</b><br>Маршруты, жизненные циклы, диплинки, секреты, <code>deny_imports</code>, циклы, базовые снимки &amp; GitHub Code Scanning.</td>
  </tr>
</table>

Также есть: **роутинг** (Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **workspaces** (`pub workspace:` / Melos), **собственные декларативные страницы отчёта**, **тёмная, светлая и системная темы**, **быстрый поиск по `⌘K`** и **отчёт на 11 языках**, с письмом справа налево для арабского и персидского.

## Сравнение flutter_atlas с другими способами

| Возможность | flutter_atlas | `dart analyze` | Flutter DevTools | Ручная документация / Mermaid | ИИ с поиском по файлам |
| --- | :---: | :---: | :---: | :---: | :---: |
| Карта экранов, навигации &amp; сценариев всего приложения | ✓ | – | Только во время выполнения | Быстро устаревает | Частично / догадки |
| Обозреватель Swagger API &amp; экспорт в OpenAPI 3.1 | ✓ | – | Только сеть | Вручную | Частично |
| Каждый факт подтверждён указанием `file:line` | ✓ | Диагностика | – | Вручную | Риск галлюцинаций |
| Работает офлайн без сборки и запуска приложения | ✓ | ✓ | Нужен запуск | ✓ | ✓ |
| Покрытие по категориям &amp; неразрешённые пробелы | ✓ | – | – | – | – |
| MCP-сервер только для чтения с 15 инструментами для ИИ-агентов | ✓ | – | – | – | – |

## Команды

| Команда | Что делает |
| --- | --- |
| `scan [path] [--out dir] [--json]` | Записывает `.flutter_atlas/atlas.json` и `atlas.html`, выводит сводку. `--languages en,fa` ограничивает языки. `--workspace` сканирует все Flutter-пакеты workspace. |
| `open [path] [--file lib/x.dart] [--out dir]` | Открывает отчёт, при желании сразу на нужном файле. |
| `check [path] [--fail-on bug\|risk\|note]` | Код выхода 0 — чисто, 1 — есть замечания, 2 — ошибка. Также `--json`, `--format github\|sarif`, `--baseline file`, `--write-baseline`. |
| `explain <file:line> [--json]` | Показывает, как сканер понимает вызовы в одной строке и какой адаптер настроить, если вызов пропущен. |
| `inspect <kind> [id] [--json]` | Выводит элементы сохранённой карты: `screens`, `state`, `api`, `storage`, `models`, `overlays`, `packages`, `files`, `findings`, `gaps`. |
| `validate [--json]` | Проверяет `flutter_atlas.yaml`, переопределения и собственные страницы. Код выхода 1 при проблемах. |
| `render [--out dir]` | Заново формирует `atlas.html` из сохранённой карты без повторного сканирования. Также `--languages`. |
| `export [--out file]` | Экспортирует HTTP-вызовы приложения в JSON формата OpenAPI 3.1 (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | Показывает, что изменилось между двумя сканированиями. Без `new.json` сканирует текущую папку. |
| `serve [path] [--port n]` | Локальный просмотр на `127.0.0.1` (порт по умолчанию `4040`) с перезагрузкой при изменении кода или конфигурации. |
| `mcp [path]` | Stdio MCP-сервер только для чтения с 15 инструментами для ИИ-агентов. |
| `init-ai [path] [--tool name] [--write]` | Создаёт конфигурацию MCP и настройку навыка для ИИ-инструментов. Без `--write` только выводит на экран. |

`explain` и `inspect` работают с текущей папкой; для другой передайте `--project path`. Добавьте `--verbose` к любой команде, чтобы увидеть полные сведения об ошибке.

## Конфигурация, переопределения и CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="Конфигурация flutter_atlas, неразрушающий слой проекта, проверка устаревания доказательств, CI-проверка по базовому снимку, SARIF 2.1.0, OpenAPI 3.1 и GitHub Action" width="840">
</p>

Необязательный файл `flutter_atlas.yaml` в корне проекта позволяет адаптировать сканер к собственным вспомогательным функциям, задать архитектурные ограничения и настроить макет отчёта:

```yaml
name: My app
exclude: ['lib/generated/**']
areas: {'lib/legacy/**': legacy}
layers: {'lib/**_gateway.dart': data}   # interface, logic, domain, data, shared
rules: {empty-handler: off}             # ids: doc/rules.md

# Your own helpers, when the scanner cannot follow them
nav_helpers: [{call: AppNav.open, target_arg: 0, route_kind: push}]
api_clients: [{call: GatewayClient.send, path_arg: 0, method_arg: method}]
state_bases: [{base: BaseController, kind: Controller}]
storage_clients: [{call: AppKv.write, op: write, key_arg: 0}]

# Limits; breaking one is a bug
deny_imports: [{from: domain, to: data, reason: Keep domain clean.}]
max_import_cycles: 0
min_translation_coverage: 95

# Report layout
panel: {landing: overview, hidden_tabs: [packages], order: [big, network]}
```

`route_kind` — это `push`, `replace`, `reset` или `modal`. Вместо `method_arg` можно указать фиксированный `method: POST`; `body_arg` и `query_arg` необязательны. `op` — это `read`, `write` или `delete`. `from` и `to` принимают слой, `area:<name>`, `package:<name>` или шаблон пути.

Оба файла слоя проекта необязательны и могут храниться в git. `atlas.json` из-за них никогда не меняется:

- `flutter_atlas/overrides.json` исправляет или добавляет факты (каждый с причиной и проверенным `file:line`) и скрывает ошибочные замечания. Отчёт открыто помечает каждое переопределение.
- `flutter_atlas/views/<id>.json` добавляет собственные декларативные страницы отчёта (KPI, markdown, таблицы, списки эндпоинтов, списки файлов, графы сценариев, карточки), отображаемые под строгой офлайн-политикой CSP.

Форматы и примеры описаны в [описании навыка](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md). После редактирования запустите `flutter_atlas validate`.

### Язык отчёта

Отчёт открывается на языке вашего браузера, если это английский, китайский (упрощённый), испанский, португальский (Бразилия), французский, немецкий, русский, японский, корейский, арабский или персидский. Язык можно сменить внизу боковой панели или задать в ссылке через `atlas.html?lang=fa`. Имена, пути, тексты приложения и замечания о здоровье кода остаются такими, какими их записало сканирование. `--languages` — другая настройка: она ограничивает, какие переводы вашего приложения попадут в отчёт.

### Использование в CI

`check --format sarif` записывает SARIF 2.1.0 для code scanning (все замечания, которых нет в базовом снимке; код выхода зависит от `--fail-on`). `export --format openapi [--out file]` записывает HTTP-вызовы приложения в формате OpenAPI 3.1.

#### Базовый снимок

`check --write-baseline` сохраняет сегодняшние замечания в `flutter_atlas_baseline.json`. После этого `check --baseline flutter_atlas_baseline.json` завершается с ошибкой только из-за новых. Записи сопоставляются по правилу, файлу и объекту (но не по номерам строк), поэтому перемещение кода не вызывает ложных срабатываний.

#### GitHub Actions

```yaml
on: pull_request
permissions:
  contents: read
  pull-requests: write   # only for comment: true
jobs:
  atlas:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: alisinaee/flutter_atlas@main
        with:
          path: .              # folder of the Flutter project
          fail-on: bug         # bug, risk or note
          baseline: ''         # such as flutter_atlas_baseline.json
          comment: 'true'      # default 'false'
          version: ''          # empty: the code of the action itself
```

Замечания отображаются как аннотации. С `comment: 'true'` action также сканирует базовый коммит и поддерживает в PR один комментарий с различиями (если у токена из форка нет прав на запись, выводится только предупреждение).

## Dart API

`scanProject` возвращает карту, а `AtlasView` предоставляет типизированные списки только для чтения для архитектурных юнит-тестов. См. [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart).

```dart
import 'package:flutter_atlas/flutter_atlas.dart';

Future<void> main() async {
  final atlas = await scanProject('.');
  final view = AtlasView(atlas);
  for (final imp in view.imports) {
    if (imp.from.layer == 'domain' && imp.to.layer == 'data') {
      throw StateError('${imp.from.path} imports ${imp.to.path}');
    }
  }
}
```

## Покрытие — это не точность

Покрытие показывается по категориям в виде **определено из общего числа**: сколько из увиденных элементов инструмент смог также определить. Общего усреднённого процента нет. Неразрешённая навигация перечисляется явно и никогда не отбрасывается молча.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="Раздел покрытия с полосами «определено из общего числа» по категориям и явным списком неразрешённых связей со ссылками file:line" width="760">
</p>

### Что охватывается

- Dart-файлы в `lib/` (кроме `*.g.dart`, `*.freezed.dart` и `lib/l10n`).
- `pubspec.yaml`, файлы переводов, настройки платформ Android, iOS и macOS.
- Git-коммит, адрес удалённого репозитория и число изменений за год, если проект находится в репозитории.

Не охватывается: маршруты и URL, вычисляемые во время выполнения, нативный код, сгенерированный код и пакеты вне сканируемой папки. В workspace каждый пакет получает свою карту ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### Измеренная точность

Измерено по эталонным ответам, составленным вручную по исходному коду («найдено» = полнота, «верно» = точность):

| Категория | 3 приложения с необычным роутингом (найдено) | (верно) | 9 приложений при разработке (найдено) | (верно) |
| --- | :---: | :---: | :---: | :---: |
| Экраны | 90% | 88% | 99% | 98% |
| Связи между экранами | 50% | 90% | 98% | 97% |
| API-вызовы | 90% | 95% | 97% | 93% |
| Состояние | 70% | 90% | 100% | 100% |
| Сохраняемые данные | 81% | 94% | 98% | 89% |
| Диалоги и сообщения | 83% | 73% | 89% | 99% |

Затем был второй слепой тест на 5 других приложениях, которые открывают экраны по-своему (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). Эталонные ответы составлены до первого сканирования по случайной выборке мест в каждом приложении, поэтому они измеряют только найденное:

| Категория | Первое сканирование (найдено) | После исправлений (найдено) |
| --- | :---: | :---: |
| Связи между экранами | 44% (26 из 59) | 88% (52 из 59) |
| Состояние | 76% (45 из 59) | 100% (59 из 59) |

После исправлений 60 случайных связей между экранами проверены вручную: 58 верны, а 2 указывают на экран загрузки, который показывается перед настоящим. Ещё 4 неверные связи известны в одном приложении. Пропущенное перечислено в [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md). Если ваше приложение открывает экраны способом, которого карта не видит, [сообщите нам](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

При первом измерении эти 3 приложения были новыми для инструмента (найдено 67% экранов и 27% связей между экранами); после этого вносились исправления, поэтому это уже не слепой тест. До поддержки HydratedBloc для сохраняемых данных было верно 93% (12 вновь найденных мест HydratedBloc в одном из приложений отсутствуют в его более старых эталонных ответах).

## Конфиденциальность и модель доказательств

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="Модель доверия flutter_atlas, основанная на доказательствах: обязательные ссылки file:line, явные пробелы unres, покрытие по категориям, защита от недоверенных входных данных, строгая офлайн-политика CSP и только локальная обработка данных" width="840">
</p>

Сканирование и отчёты остаются на вашем компьютере. Инструмент не делает сетевых запросов и не отправляет телеметрию. `serve` слушает только `127.0.0.1`.

Прежде чем делиться файлами `atlas.json` или `atlas.html`, учтите, что в них есть идентификаторы, тексты и адреса из вашего кода, а `atlas.html` также содержит путь к проекту, если сформирован с `projectRoot`. ИИ-инструмент, подключённый через `mcp`, отправляет прочитанное своему провайдеру.

## Хорошо сочетается с LOGSPY

flutter_atlas читает ваш код. [LOGSPY](https://pub.dev/packages/logspy) показывает работающее приложение: консоль, ошибки, сетевые запросы и навигацию. У обоих есть MCP-сервер, поэтому агент может увидеть неудачный запрос в LOGSPY и найти здесь код, который его отправляет.

## Подробнее

| Документ | О чём он |
| --- | --- |
| [Правила здоровья кода](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | Все 35 статических правил, уровни серьёзности и случаи, когда каждое молчит. |
| [Настройка ИИ &amp; MCP](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Фрагменты конфигурации для Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode. |
| [Архитектура](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | Конвейер сканирования и назначение каждого модуля. |
| [Схема карты](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | Полное описание формата `atlas.json` (схема 1). |
| [Workspaces](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | Поддержка многопакетных `pub workspace:` и Melos. |
| [Цели &amp; дизайн](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | Вопросы, на которые отвечает отчёт, и правила дизайна UI. |
| [Переводы](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | Как исправить перевод или добавить язык в отчёт и README. |
| [Дорожная карта](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | Что уже выпущено и что запланировано дальше. |
| [Статья: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | Что вышло, когда агент использовал карту, и что сканер пропускает в приложениях, которых раньше не видел (на английском). |
| [Пост в LinkedIn о flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | Короткое знакомство с картинками, на персидском и английском. |
| [Список изменений](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | История релизов. |

## Вопросы и идеи

Создайте [issue](https://github.com/alisinaee/flutter_atlas/issues) на GitHub. Если `flutter_atlas` помог вам разобраться во Flutter-проекте или навести в нём порядок, лайк на [pub.dev](https://pub.dev/packages/flutter_atlas) или звезда на [GitHub](https://github.com/alisinaee/flutter_atlas) помогут другим его найти.

## Автор

Автор и сопровождающий — **Ali Sinaee**, Senior Flutter Developer &amp; разработка с ИИ-агентами (`MCP`, Claude Code, Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## Лицензия

MIT © с 2026 года, [Ali Sinaee](https://alisinaee.github.io). См. [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE).
