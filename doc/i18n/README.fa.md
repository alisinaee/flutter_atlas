<div dir="rtl">

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>به دستیار کدنویسی هوش مصنوعی خود نقشه‌ای از اپ Flutter بدهید.</b><br>
  صفحه‌ها، ناوبری، وضعیت، فراخوانی‌های API و ذخیره‌سازی، هر کدام همراه با فایل و خطی که آن را ثابت می‌کند.
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <b>فارسی</b>
</p>

> این متن ترجمهٔ [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md) است. اگر تفاوتی بود، نسخهٔ انگلیسی معتبر است.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="نسخه pub"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="امتیاز pub"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="یک دستیار می‌پرسد کاربر در اپ Lichess چطور از Home به Puzzle history می‌رسد و ابزار navigation_graph با دو گام پاسخ می‌دهد: از HomeTabScreen به UserOrProfileScreen در خط 84 فایل following_carousel.dart، سپس به PuzzleHistoryScreen در خط 159 فایل user_activity.dart، فقط وقتی entry.puzzles برابر null نباشد." width="760">
</p>

<p align="center">مسیر، فایل‌ها و خط‌ها پاسخ واقعی ابزار برای اپ متن‌باز <a href="https://github.com/lichess-org/mobile">Lichess</a> هستند (543 فایل، 100 صفحه).</p>

در پروژه Flutter خود:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

به Dart 3.11 یا جدیدتر نیاز دارد. کد شما را بدون اجرا، بیلد یا تغییر می‌خواند و هیچ درخواست شبکه‌ای ارسال نمی‌کند.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">امتحان دموی زنده</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">مستندات</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">بگویید چه چیزی را از قلم انداخته</a></b>
</p>

## دستیار شما چه می‌تواند بپرسد

| پرسش | ابزار |
| --- | --- |
| کاربر چطور از این صفحه به آن صفحه می‌رسد؟ | `navigation_graph` |
| این دکمه به کدام صفحه، وضعیت و درخواست می‌رسد؟ | `trace_links` |
| کدام فایل‌ها و صفحه‌ها از این فایل استفاده می‌کنند؟ | `impact_of_file` |
| در این فایل چه چیزی هست؟ | `find_by_file` |
| این اندپوینت، کلید ذخیره‌سازی یا صفحه کجاست؟ | `search_map` |
| اسکنر چه چیزهایی را نتوانست تشخیص دهد؟ | `list_gaps` |
| خط‌های پشت آن پاسخ را نشانم بده. | `get_evidence` |

در مجموع 15 ابزار وجود دارد. آن‌ها پروژه را می‌خوانند و هرگز کد شما را ویرایش نمی‌کنند. سرور در اولین استفاده اسکن می‌کند، اگر فایل‌ها بعد از اسکن تغییر کرده باشند پاسخ‌ها را با `stale` علامت می‌زند و آنچه را نتوانسته تشخیص دهد، به‌جای حدس زدن، فهرست می‌کند.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="گردش کار سرور stdio MCP در flutter_atlas با 15 ابزار و پشتیبانی از 7 ویرایشگر کدنویسی هوش مصنوعی: 10 ابزار پرس‌وجو، 2 ابزار عیب‌یابی و اعتبارسنجی و 3 ابزار نگهداری محلی" width="840">
</p>

با Claude Code، Codex، Cursor، VS Code همراه با Copilot، Gemini CLI، Antigravity و OpenCode کار می‌کند. تنظیمات هر کدام در [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) آمده است. پوشه پلاگین `ai/` است.

## همان نقشه برای شما

دستور `flutter_atlas scan --open` یک فایل HTML آفلاین می‌نویسد. دستور `flutter_atlas serve` آن را روی `http://127.0.0.1:4040` نمایش می‌دهد و با تغییر کد، دوباره بارگذاری می‌کند. `.flutter_atlas/` را به `.gitignore` خود اضافه کنید.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="گزارش HTML آفلاین روی Lichess Mobile در حال گشتن در داشبورد، نقشه اپ، کاوشگر API، متن‌ها، نمودارها و یافته‌های سلامت" width="760">
</p>

برای باز کردن هر نما در دموی زنده، روی اسکرین‌شات آن کلیک کنید.

### داشبورد، نقشه اپ و جریان‌های کاربر

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="نمای کلی داشبورد با شاخص‌های KPI، تفکیک قابل‌جستجوی فیچرها و خلاصه سلامت روی Lichess Mobile" width="100%"></a><br><b>نمای کلی داشبورد</b><br>شاخص‌های KPI، کارت‌های قابل‌جستجوی فیچر، خلاصه سلامت و پرش سریع، با پشتوانه شواهد <code>file:line</code>.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="نقشه دسته‌بندی‌شده اپ از شروع تا پایان در حالت ستون‌ها با فیچرها، برچسب‌های مسیر، یال‌ها و پنل خلاصه" width="100%"></a><br><b>نقشه دسته‌بندی‌شده اپ (Start &rarr; End)</b><br>جابه‌جایی بین حالت‌های گراف، ستون‌ها و لیست. بررسی نقاط ورود، فیچرهای بدون لینک و وابستگی‌های کد.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="نمای وایرفریم جریان کاربر در E-Commerce Shop با انتخاب User Profile، همراه با شرط‌ها و وایرفریم ساخته‌شده از کد" width="100%"></a><br><b>جریان کاربر &amp; وایرفریم صفحه‌ها</b><br>وایرفریم‌های ساخته‌شده از کد با گاردهای شرطی (<code>if state is UserLogged</code>)، یال‌های ورودی و کنترل‌های ردیابی.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="نمودار توالی اکشن که یک لمس را از ویجت تا کنترلر Riverpod، ریپازیتوری و فراخوانی POST API دنبال می‌کند" width="100%"></a><br><b>اکشن‌ها &amp; توالی فراخوانی‌ها</b><br>لمس دکمه‌ها را در مسیر widget &rarr; state holder &rarr; repository &rarr; HTTP/storage به‌صورت نمودار توالی درون‌خطی دنبال کنید.</td>
  </tr>
</table>

### کاوشگر Swagger API، وضعیت، ذخیره‌سازی و متن‌ها

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="کاوشگر API به سبک Swagger با اندپوینت‌ها، هدرها، پارامترهای کوئری، اسکیمای DTO و نمونه JSON" width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>فراخوانی‌های REST، WS، Firestore &amp; Supabase، نام‌های ارسالی <code>@JsonKey</code>، مدل‌های DTO، نمونه JSON &amp; خروجی OpenAPI.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="نمای مدیریت وضعیت که متدهای Riverpod Notifier در PuzzleController را به تغییرهای state.copyWith نگاشت می‌کند" width="100%"></a><br><b>بازرس مدیریت وضعیت</b><br>Riverpod، Bloc، Cubit، Signals، Hooks، Redux &amp; موارد دیگر &mdash; نگاشت متدها به تغییرهای وضعیت و برجسته کردن وضعیت‌های خطا.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="جدول ذخیره‌سازی و مدل‌ها با کلیدهای SharedPreferences و پایگاه داده و محل دقیق خواندن و نوشتن" width="100%"></a><br><b>ذخیره‌سازی &amp; کلیدهای داده</b><br>بررسی محل‌های خواندن، نوشتن و حذف در SharedPreferences، SecureStorage، Hive، Drift، sqflite، Isar، ObjectBox &amp; HydratedBloc.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="استودیوی متن‌های RTL و LTR که کلیدهای ترجمه و رشته‌های هاردکدشده را مقایسه می‌کند" width="100%"></a><br><b>استودیوی متن‌ها (RTL/LTR)</b><br>کلیدهای ARB، Slang، <code>easy_localization</code> (YAML/CSV) &amp; GetX در کنار متن‌های هاردکدشده UI، با کپی کلید &amp; فیلتر.</td>
  </tr>
</table>

### نمودارهای مهندسی درون‌خطی و قانون‌های دقیق سلامت

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="نمودارهای مهندسی درون‌خطی که گراف ناوبری را با نوار جزئیات درون‌خطی نشان می‌دهد" width="100%"></a><br><b>8 نمودار مهندسی درون‌خطی</b><br>زمینه، لایه‌ها، ماتریس، کلاس‌ها، نقاط داغ، ناوبری، توالی &amp; وضعیت &mdash; بررسی بدون از دست دادن رشته کار.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="نمای یافته‌های سلامت با فهرست 35 قانون ایستا، فیلتر شدت و لینک‌های شواهد" width="100%"></a><br><b>35 قانون سلامت &amp; SARIF 2.1.0</b><br>مسیرها، چرخه‌های عمر، دیپ‌لینک‌ها، اطلاعات محرمانه، <code>deny_imports</code>، وابستگی‌های چرخشی، خط مبنا &amp; GitHub Code Scanning.</td>
  </tr>
</table>

همچنین شامل: **مسیریابی** (Navigator، `go_router`، `auto_route`، GetX، Fluro، Beamer، Routemaster، Qlevar)، **Workspaceها** (`pub workspace:` / Melos)، **صفحه‌های گزارش سفارشی اعلانی**، **پوسته‌های تیره، روشن و سیستم**، **جستجوی سریع `⌘K`** و **گزارش به 11 زبان**، با چیدمان راست‌به‌چپ برای عربی و فارسی.

## مقایسه flutter_atlas با ابزارهای دیگر

| قابلیت | flutter_atlas | `dart analyze` | Flutter DevTools | مستندات دستی / Mermaid | جستجوی فایل‌ها با AI |
| --- | :---: | :---: | :---: | :---: | :---: |
| نقشه صفحه‌ها، ناوبری &amp; جریان در کل اپ | ✓ | – | فقط زمان اجرا | زود قدیمی می‌شود | ناقص / حدسی |
| کاوشگر Swagger API &amp; خروجی OpenAPI 3.1 | ✓ | – | فقط شبکه | دستی | ناقص |
| شواهد `file:line` برای هر داده | ✓ | پیام‌های تشخیصی | – | دستی | خطر توهم مدل |
| کار آفلاین بدون بیلد یا اجرای اپ | ✓ | ✓ | نیاز به اجرای اپ | ✓ | ✓ |
| پوشش هر دسته &amp; خلأهای حل‌نشده | ✓ | – | – | – | – |
| سرور MCP فقط‌خواندنی با 15 ابزار برای دستیارهای هوش مصنوعی | ✓ | – | – | – | – |

## دستورها

| دستور | کارکرد |
| --- | --- |
| `scan [path] [--out dir] [--json]` | فایل‌های `.flutter_atlas/atlas.json` و `atlas.html` را می‌نویسد و خلاصه‌ای چاپ می‌کند. گزینه `--languages en,fa` زبان‌ها را محدود می‌کند. گزینه `--workspace` همه پکیج‌های Flutter یک workspace را اسکن می‌کند. |
| `open [path] [--file lib/x.dart] [--out dir]` | گزارش را باز می‌کند و در صورت نیاز مستقیم به یک فایل می‌رود. |
| `check [path] [--fail-on bug\|risk\|note]` | کد خروج 0 یعنی بدون مشکل، 1 یعنی یافته، 2 یعنی خطا. گزینه‌های دیگر: `--json`، `--format github\|sarif`، `--baseline file`، `--write-baseline`. |
| `explain <file:line> [--json]` | نشان می‌دهد اسکنر از فراخوانی‌های یک خط چه برداشتی دارد و اگر چیزی جا افتاده، کدام آداپتور باید تنظیم شود. |
| `inspect <kind> [id] [--json]` | موارد ذخیره‌شده در نقشه را چاپ می‌کند: `screens`، `state`، `api`، `storage`، `models`، `overlays`، `packages`، `files`، `findings`، `gaps`. |
| `validate [--json]` | فایل `flutter_atlas.yaml`، اورراید‌ها و صفحه‌های سفارشی را بررسی می‌کند. در صورت مشکل، کد خروج 1 است. |
| `render [--out dir]` | فایل `atlas.html` را از روی نقشه ذخیره‌شده، بدون اسکن دوباره، از نو می‌سازد. گزینه `--languages` را هم می‌پذیرد. |
| `export [--out file]` | فراخوانی‌های HTTP اپ را به‌صورت JSON با فرمت OpenAPI 3.1 خروجی می‌گیرد (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | تغییرات بین دو اسکن را نشان می‌دهد. بدون `new.json`، پوشه فعلی را اسکن می‌کند. |
| `serve [path] [--port n]` | پیش‌نمایش محلی روی `127.0.0.1` (پورت پیش‌فرض `4040`) که با تغییر کد یا تنظیمات دوباره بارگذاری می‌شود. |
| `mcp [path]` | سرور stdio MCP فقط‌خواندنی با 15 ابزار برای دستیارهای کدنویسی هوش مصنوعی. |
| `init-ai [path] [--tool name] [--write]` | تنظیمات MCP و skill را برای ابزارهای کدنویسی هوش مصنوعی می‌سازد. بدون `--write` فقط آن‌ها را چاپ می‌کند. |

دستورهای `explain` و `inspect` روی پوشه فعلی کار می‌کنند؛ برای پوشه دیگر `--project path` را بدهید. برای دیدن جزئیات کامل خطا، `--verbose` را به هر دستوری اضافه کنید.

## پیکربندی، اورراید و CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="پیکربندی flutter_atlas، لایه غیرمخرب پروژه، بررسی کهنگی شواهد، دروازه CI با خط مبنا، SARIF 2.1.0، OpenAPI 3.1 و GitHub Action" width="840">
</p>

با فایل اختیاری `flutter_atlas.yaml` در ریشه پروژه می‌توانید اسکنر را با توابع کمکی سفارشی سازگار کنید، محدودیت‌های معماری را اعمال کنید و چیدمان گزارش را تغییر دهید:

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

مقدار `route_kind` یکی از `push`، `replace`، `reset` یا `modal` است. به‌جای `method_arg` می‌توان مقدار ثابتی مانند `method: POST` گذاشت؛ `body_arg` و `query_arg` اختیاری‌اند. مقدار `op` برابر `read`، `write` یا `delete` است. کلیدهای `from` و `to` یک لایه، `area:<name>`، `package:<name>` یا الگوی مسیر می‌گیرند.

هر دو فایل لایه پروژه اختیاری‌اند و می‌توان آن‌ها را در git کامیت کرد. فایل `atlas.json` هرگز به‌خاطر آن‌ها تغییر نمی‌کند:

- فایل `flutter_atlas/overrides.json` داده‌ها را اصلاح یا اضافه می‌کند (هر کدام با دلیل و `file:line` تأییدشده) و یافته‌های نادرست را پنهان می‌کند. گزارش، هر اورراید را آشکارا برچسب می‌زند.
- فایل `flutter_atlas/views/<id>.json` صفحه‌های گزارش سفارشی اعلانی اضافه می‌کند (شاخص‌های KPI، markdown، جدول، لیست اندپوینت، لیست فایل، گراف جریان، کارت) که تحت CSP سخت‌گیرانه آفلاین نمایش داده می‌شوند.

فرمت‌ها و مثال‌ها در [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md) آمده است. بعد از ویرایش، `flutter_atlas validate` را اجرا کنید.

### زبان گزارش

اگر زبان مرورگر شما انگلیسی، چینی (ساده‌شده)، اسپانیایی، پرتغالی (برزیل)، فرانسوی، آلمانی، روسی، ژاپنی، کره‌ای، عربی یا فارسی باشد، گزارش به همان زبان باز می‌شود. می‌توانید آن را از پایین نوار کناری تغییر دهید یا با `atlas.html?lang=fa` به یک زبان مشخص لینک بدهید. نام‌ها، مسیرها، متن‌های اپ و یافته‌های سلامت همان‌طور که در اسکن نوشته شده‌اند می‌مانند. گزینه `--languages` تنظیم دیگری است: مشخص می‌کند کدام ترجمه‌های اپ شما در گزارش بیاید.

### استفاده در CI

دستور `check --format sarif` خروجی SARIF 2.1.0 برای اسکن کد می‌نویسد (همه یافته‌هایی که در خط مبنا نیستند؛ کد خروج تابع `--fail-on` است). دستور `export --format openapi [--out file]` فراخوانی‌های HTTP اپ را با فرمت OpenAPI 3.1 می‌نویسد.

#### خط مبنا

دستور `check --write-baseline` یافته‌های امروز را در `flutter_atlas_baseline.json` ثبت می‌کند. از آن پس `check --baseline flutter_atlas_baseline.json` فقط با یافته‌های جدید شکست می‌خورد. موارد بر اساس قانون، فایل و موضوع تطبیق داده می‌شوند (هرگز بر اساس شماره خط)، پس جابه‌جا کردن کد باعث خطای کاذب نمی‌شود.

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

یافته‌ها به‌صورت annotation نمایش داده می‌شوند. با `comment: 'true'`، اکشن کامیت پایه را هم اسکن می‌کند و یک کامنت diff را در PR به‌روز نگه می‌دارد (اگر توکن fork دسترسی نوشتن نداشته باشد، فقط هشدار ثبت می‌کند).

## API زبان Dart

تابع `scanProject` نقشه را برمی‌گرداند و `AtlasView` لیست‌های تایپ‌شده و فقط‌خواندنی برای تست‌های واحد معماری ارائه می‌دهد. [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart) را ببینید.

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

## پوشش به معنی دقت نیست

پوشش برای هر دسته به‌صورت **تشخیص‌داده‌شده از کل** گزارش می‌شود: از مواردی که ابزار دیده، چند مورد را توانسته تشخیص دهد. درصد کلی ترکیبی وجود ندارد. ناوبری حل‌نشده صریحاً فهرست می‌شود و هرگز بی‌صدا حذف نمی‌شود.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="نمای پوشش با نوارهای تشخیص‌داده‌شده از کل برای هر دسته و لینک‌های حل‌نشده با ارجاع file:line" width="760">
</p>

### چه چیزهایی پوشش داده می‌شود

- فایل‌های Dart در `lib/` (به‌جز `*.g.dart`، `*.freezed.dart` و `lib/l10n`).
- فایل `pubspec.yaml`، فایل‌های ترجمه و تنظیمات پلتفرم Android، iOS و macOS.
- کامیت git، آدرس remote و تعداد تغییرات سالانه، اگر پروژه داخل یک مخزن باشد.

خارج از پوشش: مسیرها و URLهایی که در زمان اجرا محاسبه می‌شوند، کد native، کد تولیدشده و پکیج‌های بیرون از پوشه اسکن‌شده. در workspace هر پکیج نقشه خودش را دارد ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### دقت اندازه‌گیری‌شده

اندازه‌گیری‌شده با پاسخ‌نامه‌هایی که دستی از روی سورس نوشته شده‌اند («پیداشده» = recall و «درست» = precision):

| دسته | 3 اپ با مسیریابی نامعمول (پیداشده) | (درست) | 9 اپ دوره توسعه (پیداشده) | (درست) |
| --- | :---: | :---: | :---: | :---: |
| صفحه‌ها | 90% | 88% | 99% | 98% |
| لینک بین صفحه‌ها | 50% | 90% | 98% | 97% |
| فراخوانی‌های API | 90% | 95% | 97% | 93% |
| وضعیت | 70% | 90% | 100% | 100% |
| داده ذخیره‌شده | 81% | 94% | 98% | 89% |
| دیالوگ‌ها و پیام‌ها | 83% | 73% | 89% | 99% |

سپس آزمون کور دوم روی 5 اپ دیگر انجام شد که صفحه‌ها را به روش خودشان باز می‌کنند (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). پاسخ‌نامه پیش از اولین اسکن و از روی نمونه‌ای تصادفی از محل‌ها در هر اپ نوشته شد، پس فقط موارد پیداشده را می‌سنجد:

| دسته | اسکن اول (پیداشده) | بعد از اصلاحات (پیداشده) |
| --- | :---: | :---: |
| لینک بین صفحه‌ها | 44% (26 از 59) | 88% (52 از 59) |
| وضعیت | 76% (45 از 59) | 100% (59 از 59) |

بعد از اصلاحات، 60 لینک تصادفی بین صفحه‌ها دستی بررسی شد: 58 مورد درست بود و 2 مورد نام صفحه بارگذاری را می‌آورد که پیش از صفحه اصلی نشان داده می‌شود. 4 لینک نادرست دیگر هم در یک اپ شناخته شده است. موارد پیدانشده در [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md) آمده‌اند. اگر اپ شما صفحه‌ها را طوری باز می‌کند که نقشه نمی‌بیند، [به ما بگویید](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

این 3 اپ در اولین اندازه‌گیری دیده‌نشده بودند (صفحه‌ها 67% و لینک بین صفحه‌ها 27% پیداشده)؛ بعد از آن اصلاحاتی انجام شد، پس دیگر آزمون کور نیستند. دقت داده ذخیره‌شده پیش از پشتیبانی از HydratedBloc برابر 93% بود (12 محل HydratedBloc که تازه در یکی از اپ‌ها پیدا شده‌اند، در پاسخ‌نامه قدیمی آن نیستند).

## مدل حریم خصوصی و شواهد

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="مدل اعتماد شواهدمحور flutter_atlas: شواهد اجباری file:line، خلأهای صریح unres، پوشش هر دسته، محافظت در برابر ورودی نامطمئن، CSP سخت‌گیرانه آفلاین و مرزهای حریم خصوصی کاملاً محلی" width="840">
</p>

اسکن‌ها و گزارش‌ها روی دستگاه خودتان می‌مانند. ابزار هیچ درخواست شبکه‌ای ارسال نمی‌کند و هیچ تله‌متری نمی‌فرستد. دستور `serve` فقط روی `127.0.0.1` گوش می‌دهد.

پیش از اشتراک‌گذاری `atlas.json` یا `atlas.html` توجه کنید که شناسه‌ها، متن‌ها و آدرس‌های کد شما در آن‌ها هست و `atlas.html` اگر با `projectRoot` رندر شود، مسیر پروژه را هم دارد. ابزار هوش مصنوعی متصل از طریق `mcp` هر چه بخواند برای ارائه‌دهنده آن ابزار می‌فرستد.

## در کنار LOGSPY

flutter_atlas کد شما را می‌خواند. [LOGSPY](https://pub.dev/packages/logspy) برنامه‌ی در حال اجرا را نشان می‌دهد: کنسول، خطاها، درخواست‌های شبکه و ناوبری. هر دو سرور MCP دارند، پس ایجنت می‌تواند درخواست ناموفق را در LOGSPY ببیند و کدی را که آن را می‌فرستد اینجا پیدا کند.

## بیشتر بدانید

| سند | موضوع |
| --- | --- |
| [قانون‌های سلامت](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | هر 35 قانون ایستا، شدت آن‌ها و اینکه هر کدام چه وقت ساکت می‌ماند. |
| [راه‌اندازی AI &amp; MCP](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | نمونه تنظیمات برای Claude، Codex، Antigravity، Cursor، Copilot، Gemini CLI &amp; OpenCode. |
| [معماری](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | خط لوله اسکن و کار هر ماژول. |
| [اسکیمای نقشه](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | فرمت کامل `atlas.json` (اسکیمای 1). |
| [Workspaceها](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | پشتیبانی از `pub workspace:` چندپکیجی و Melos. |
| [اهداف &amp; طراحی](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | پرسش‌هایی که گزارش پاسخ می‌دهد و قانون‌های طراحی UI. |
| [ترجمه‌ها](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | روش اصلاح یک ترجمه یا افزودن زبان به گزارش و README. |
| [نقشه راه](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | آنچه منتشر شده و آنچه برای بعد برنامه‌ریزی شده. |
| [مقاله: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | وقتی یک ایجنت از نقشه استفاده کرد چه شد، و اسکنر در برنامه‌هایی که قبلاً ندیده بود چه چیزهایی را پیدا نمی‌کند (به انگلیسی). |
| [پست لینکدین درباره‌ی flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | معرفی کوتاه با عکس، به فارسی و انگلیسی. |
| [تغییرات نسخه‌ها](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | تاریخچه انتشار. |

## پرسش‌ها و ایده‌ها

در GitHub یک [issue](https://github.com/alisinaee/flutter_atlas/issues) باز کنید. اگر `flutter_atlas` به شما در فهمیدن یا تمیز کردن یک کدبیس Flutter کمک کرده، یک لایک در [pub.dev](https://pub.dev/packages/flutter_atlas) یا یک ستاره در [GitHub](https://github.com/alisinaee/flutter_atlas) به دیگران کمک می‌کند آن را پیدا کنند.

## سازنده

ساخته و نگهداری‌شده توسط **Ali Sinaee** — توسعه‌دهنده ارشد Flutter &amp; مهندسی دستیارهای هوش مصنوعی (`MCP`، Claude Code، Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## مجوز

MIT © 2026-تاکنون [Ali Sinaee](https://alisinaee.github.io). فایل [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE) را ببینید.

</div>
