<div dir="rtl">

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>امنح وكيل البرمجة بالذكاء الاصطناعي خريطة لتطبيق Flutter الخاص بك.</b><br>
  الشاشات والتنقل والحالة واستدعاءات API والتخزين، ولكلٍّ منها الملف والسطر اللذان يثبتانه.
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
  &middot; <b>العربية</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> هذه ترجمة لملف [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md). عند وجود اختلاف تُعتمد النسخة الإنجليزية.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="إصدار pub"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="نقاط pub"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="يسأل وكيلٌ كيف ينتقل المستخدم من Home إلى Puzzle history في تطبيق Lichess، فتجيب أداة navigation_graph بخطوتين: من HomeTabScreen إلى UserOrProfileScreen في السطر 84 من following_carousel.dart، ثم إلى PuzzleHistoryScreen في السطر 159 من user_activity.dart، فقط عندما لا تكون entry.puzzles قيمة null." width="760">
</p>

<p align="center">المسار والملفات والأسطر هي إجابة الأداة الفعلية عن <a href="https://github.com/lichess-org/mobile">تطبيق Lichess</a> مفتوح المصدر (543 ملفًا، 100 شاشة).</p>

في مشروع Flutter الخاص بك:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

يتطلب Dart 3.11 أو أحدث. يقرأ الكود دون تشغيله أو بنائه أو تغييره، ولا يرسل أي طلبات عبر الشبكة.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">جرّب العرض الحي</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">التوثيق</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">أخبرنا بما فاته</a></b>
</p>

## ما يمكن لوكيلك أن يسأل عنه

| السؤال | الأداة |
| --- | --- |
| كيف ينتقل المستخدم من هذه الشاشة إلى تلك؟ | `navigation_graph` |
| إلى أي شاشة وحالة وطلب يصل هذا الزر؟ | `trace_links` |
| ما الملفات والشاشات التي تستخدم هذا الملف؟ | `impact_of_file` |
| ماذا يوجد في هذا الملف؟ | `find_by_file` |
| أين توجد نقطة النهاية هذه أو مفتاح التخزين أو الشاشة؟ | `search_map` |
| ما الذي تعذّر على الفاحص حلّه؟ | `list_gaps` |
| اعرض لي الأسطر التي تستند إليها تلك الإجابة. | `get_evidence` |

توجد 15 أداة. تقرأ المشروع ولا تعدّل الكود أبدًا. يفحص الخادم عند أول استخدام، ويضع علامة `stale` على الإجابات عندما تتغير الملفات بعد الفحص، ويسرد ما تعذّر عليه حلّه بدلًا من التخمين.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="سير عمل خادم MCP من flutter_atlas عبر stdio بخمس عشرة أداة، يدعم 7 محررات برمجة بالذكاء الاصطناعي، مع 10 أدوات استعلام وأداتين للتشخيص والتحقق و3 أدوات صيانة محلية" width="840">
</p>

يعمل مع Claude Code وCodex وCursor وVS Code مع Copilot وGemini CLI وAntigravity وOpenCode. إعدادات كل منها في [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). مجلد الإضافة هو `ai/`.

## الخريطة نفسها لك أنت

يكتب `flutter_atlas scan --open` ملف HTML واحدًا يعمل دون اتصال. ويعرضه `flutter_atlas serve` على `http://127.0.0.1:4040` ويعيد التحميل عند تغيّر الكود. أضف `.flutter_atlas/` إلى ملف `.gitignore`.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="تقرير HTML دون اتصال لتطبيق Lichess Mobile، يتنقل بين لوحة المعلومات وخريطة التطبيق ومستكشف API والنصوص والمخططات ونتائج سلامة الكود" width="760">
</p>

انقر على أي لقطة شاشة لفتح طريقة العرض تلك في العرض الحي.

### لوحة المعلومات وخريطة التطبيق ومسارات المستخدم

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="نظرة عامة في لوحة المعلومات مع مؤشرات الأداء وتفصيل للميزات قابل للبحث وملخص لسلامة الكود في Lichess Mobile" width="100%"></a><br><b>نظرة عامة في لوحة المعلومات</b><br>مؤشرات الأداء، وبطاقات ميزات قابلة للبحث، وملخص سلامة الكود، وانتقالات سريعة تستند إلى أدلة <code>file:line</code>.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="خريطة تطبيق مصنَّفة من البداية إلى النهاية في وضع الأعمدة تعرض الميزات وشارات المسارات والروابط ولوحة الملخص" width="100%"></a><br><b>خريطة التطبيق المصنَّفة من البداية إلى النهاية (Start &rarr; End)</b><br>بدّل بين أوضاع الرسم البياني والأعمدة والقائمة. افحص نقاط الدخول والميزات غير المربوطة واعتماديات الكود.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="مخطط هيكلي لمسار المستخدم في E-Commerce Shop مع تحديد User Profile، يعرض الشروط ومخططًا هيكليًا مبنيًا من الكود" width="100%"></a><br><b>مسار المستخدم &amp; المخططات الهيكلية للشاشات</b><br>مخططات هيكلية مولَّدة من الكود مع شروط الحماية (<code>if state is UserLogged</code>) والروابط الواردة وعناصر التحكم في التتبّع.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="مخطط تسلسل للإجراءات يتتبّع ضغطة من عنصر الواجهة إلى متحكم Riverpod ثم المستودع ثم استدعاء POST API" width="100%"></a><br><b>الإجراءات &amp; تسلسلات الاستدعاء</b><br>تتبّع ضغطات الأزرار على المسار ⁦widget &rarr; state holder &rarr; repository &rarr; HTTP/storage⁩ في مخططات تسلسل مضمَّنة.</td>
  </tr>
</table>

### مستكشف Swagger API والحالة والتخزين والنصوص

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="مستكشف API بأسلوب Swagger يعرض نقاط النهاية والترويسات ومعاملات الاستعلام ومخططات DTO وأمثلة JSON" width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>استدعاءات REST وWS وFirestore &amp; Supabase، وأسماء الحقول المرسلة <code>@JsonKey</code>، ونماذج DTO، وأمثلة JSON &amp; تصدير OpenAPI.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="طريقة عرض إدارة الحالة تعرض دوال PuzzleController من نوع Riverpod Notifier مربوطة بتغييرات state.copyWith" width="100%"></a><br><b>فاحص إدارة الحالة</b><br>Riverpod وBloc وCubit وSignals وHooks وRedux &amp; غيرها &mdash; يربط الدوال بتغييرات الحالة ويبرز حالات الخطأ.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="جدول التخزين والنماذج يسرد مفاتيح SharedPreferences وقاعدة البيانات مع مواضع القراءة والكتابة الدقيقة" width="100%"></a><br><b>التخزين &amp; مفاتيح البيانات</b><br>راجع مواضع القراءة والكتابة والحذف عبر SharedPreferences وSecureStorage وHive وDrift وsqflite وIsar وObjectBox &amp; HydratedBloc.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="استوديو النصوص RTL وLTR يقارن المفاتيح المترجمة والنصوص المكتوبة في الكود" width="100%"></a><br><b>استوديو النصوص (RTL/LTR)</b><br>مفاتيح ARB وSlang و<code>easy_localization</code> (YAML/CSV) &amp; GetX إلى جانب نصوص UI المكتوبة في الكود، مع نسخ المفاتيح &amp; عوامل التصفية.</td>
  </tr>
</table>

### المخططات الهندسية المضمَّنة وقواعد سلامة الكود الدقيقة

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="المخططات الهندسية المضمَّنة تعرض مخطط التنقل مع شريط تفاصيل مضمَّن" width="100%"></a><br><b>8 مخططات هندسية مضمَّنة</b><br>السياق والطبقات والمصفوفة والأصناف وبؤر التغيير والتنقل والتسلسل &amp; الحالة &mdash; افحصها دون أن تفقد مسارك.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="طريقة عرض نتائج سلامة الكود تسرد 35 قاعدة ثابتة مع عوامل تصفية حسب الخطورة وروابط للأدلة" width="100%"></a><br><b>35 قاعدة لسلامة الكود &amp; SARIF 2.1.0</b><br>المسارات ودورات الحياة والروابط العميقة والأسرار و<code>deny_imports</code> والحلقات وخطوط الأساس &amp; GitHub Code Scanning.</td>
  </tr>
</table>

ويشمل أيضًا: **التوجيه** (Navigator و`go_router` و`auto_route` وGetX وFluro وBeamer وRoutemaster وQlevar)، و**مساحات العمل** (`pub workspace:` / Melos)، و**صفحات تقرير تصريحية مخصصة**، و**سمات داكنة وفاتحة ومطابقة للنظام**، و**بحثًا سريعًا `⌘K`**، و**تقريرًا بإحدى عشرة لغة**، من اليمين إلى اليسار للعربية والفارسية.

## مقارنة flutter_atlas بغيره

| القدرة | flutter_atlas | `dart analyze` | Flutter DevTools | توثيق يدوي / Mermaid | ذكاء اصطناعي يبحث بـ grep في الملفات |
| --- | :---: | :---: | :---: | :---: | :---: |
| خريطة الشاشات والتنقل &amp; المسارات للتطبيق كله | ✓ | – | أثناء التشغيل فقط | يتقادم بسرعة | جزئي / تخمينات |
| مستكشف Swagger API &amp; تصدير OpenAPI 3.1 | ✓ | – | الشبكة فقط | يدوي | جزئي |
| كل معلومة مدعومة بدليل `file:line` | ✓ | التشخيصات | – | يدوي | خطر الهلوسة |
| يعمل دون اتصال، بلا بناء أو تطبيق قيد التشغيل | ✓ | ✓ | يتطلب تشغيل التطبيق | ✓ | ✓ |
| تغطية لكل فئة &amp; ثغرات غير محلولة | ✓ | – | – | – | – |
| خادم MCP للقراءة فقط بخمس عشرة أداة لوكلاء الذكاء الاصطناعي | ✓ | – | – | – | – |

## الأوامر

| الأمر | وظيفته |
| --- | --- |
| `scan [path] [--out dir] [--json]` | يكتب `.flutter_atlas/atlas.json` و`atlas.html` ويطبع ملخصًا. يحدّ `--languages en,fa` من اللغات. يفحص `--workspace` كل حزم Flutter في مساحة العمل. |
| `open [path] [--file lib/x.dart] [--out dir]` | يفتح التقرير، مع إمكانية الانتقال مباشرةً إلى ملف. |
| `check [path] [--fail-on bug\|risk\|note]` | رمز الخروج: 0 سليم، 1 توجد نتائج، 2 خطأ. وأيضًا `--json` و`--format github\|sarif` و`--baseline file` و`--write-baseline`. |
| `explain <file:line> [--json]` | يعرض كيف يفسّر الفاحص الاستدعاءات في سطر واحد، وأي محوّل ينبغي إعداده إن فاته شيء. |
| `inspect <kind> [id] [--json]` | يطبع عناصر الخريطة المحفوظة: `screens` و`state` و`api` و`storage` و`models` و`overlays` و`packages` و`files` و`findings` و`gaps`. |
| `validate [--json]` | يتحقق من `flutter_atlas.yaml` وملفات التجاوز والصفحات المخصصة. رمز الخروج 1 عند وجود مشكلات. |
| `render [--out dir]` | يعيد إنشاء `atlas.html` من الخريطة المحفوظة دون إعادة الفحص. وأيضًا `--languages`. |
| `export [--out file]` | يصدّر استدعاءات HTTP في التطبيق بصيغة OpenAPI 3.1 JSON (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | يعرض ما تغيّر بين فحصين. دون `new.json` يفحص المجلد الحالي. |
| `serve [path] [--port n]` | معاينة محلية على `127.0.0.1` (المنفذ الافتراضي `4040`) تعيد التحميل عند تغيّر الكود أو الإعدادات. |
| `mcp [path]` | خادم MCP عبر stdio للقراءة فقط بخمس عشرة أداة لوكلاء البرمجة بالذكاء الاصطناعي. |
| `init-ai [path] [--tool name] [--write]` | يولّد إعدادات MCP والمهارة لأدوات البرمجة بالذكاء الاصطناعي. يطبعها فقط ما لم يُستخدم `--write`. |

يعمل `explain` و`inspect` على المجلد الحالي؛ مرّر `--project path` لمجلد آخر. أضف `--verbose` إلى أي أمر لعرض تفاصيل الأخطاء كاملة.

## الإعدادات وملفات التجاوز وCI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="إعدادات flutter_atlas وطبقة المشروع غير المتلفة ومدقق انحراف الأدلة وبوابة CI بخط الأساس وSARIF 2.1.0 وOpenAPI 3.1 وGitHub Action" width="840">
</p>

يتيح لك الملف الاختياري `flutter_atlas.yaml` في جذر المشروع تكييف الفاحص مع دوالك المساعدة المخصصة، وفرض حدود معمارية، وتخصيص تخطيط التقرير:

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

قيمة `route_kind` هي `push` أو `replace` أو `reset` أو `modal`. ويمكن استخدام قيمة ثابتة `method: POST` بدلًا من `method_arg`؛ و`body_arg` و`query_arg` اختياريان. قيمة `op` هي `read` أو `write` أو `delete`. يقبل `from` و`to` طبقة أو `area:<name>` أو `package:<name>` أو نمط مسار.

ملفا طبقة المشروع كلاهما اختياري ويمكن إيداعهما في git. ولا يتغير `atlas.json` أبدًا بسببهما:

- يصحّح `flutter_atlas/overrides.json` المعلومات أو يضيفها (لكل منها سبب و`file:line` متحقق منه)، ويخفي النتائج الخاطئة. ويُظهر التقرير بوضوح علامة على كل تجاوز.
- يضيف `flutter_atlas/views/<id>.json` صفحات تقرير تصريحية مخصصة (مؤشرات أداء، Markdown، جداول، قوائم نقاط نهاية، قوائم ملفات، رسوم مسارات، بطاقات) تُعرض ضمن CSP صارمة دون اتصال.

الصيغ والأمثلة في ملف [المهارة](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md). شغّل `flutter_atlas validate` بعد التعديل.

### لغة التقرير

يُفتح التقرير بلغة متصفحك إذا كانت الإنجليزية أو الصينية (المبسطة) أو الإسبانية أو البرتغالية (البرازيل) أو الفرنسية أو الألمانية أو الروسية أو اليابانية أو الكورية أو العربية أو الفارسية. غيّرها من أسفل الشريط الجانبي، أو ضع رابطًا إلى لغة محددة باستخدام `atlas.html?lang=fa`. تبقى الأسماء والمسارات ونصوص التطبيق ونتائج سلامة الكود كما كتبها الفحص. أما `--languages` فإعداد مختلف: إنه يحدّ من ترجمات تطبيقك التي يتضمنها التقرير.

### الاستخدام في CI

يكتب `check --format sarif` ملف SARIF 2.1.0 لفحص الكود (كل نتيجة ليست في خط الأساس؛ ويتبع رمز الخروج `--fail-on`). ويكتب `export --format openapi [--out file]` استدعاءات HTTP التي يجريها التطبيق بصيغة OpenAPI 3.1.

#### خط الأساس

يسجّل `check --write-baseline` نتائج اليوم في `flutter_atlas_baseline.json`. وبعدها لا يفشل `check --baseline flutter_atlas_baseline.json` إلا عند ظهور نتائج جديدة. تُطابَق الإدخالات بالقاعدة والملف والموضوع (لا بأرقام الأسطر أبدًا)، لذا لا يسبب نقل الكود إخفاقات زائفة.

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

تظهر النتائج على هيئة تعليقات توضيحية. ومع `comment: 'true'` يفحص الإجراء أيضًا الإيداع الأساسي ويحتفظ بتعليق واحد في PR يعرض الفروق (ويكتفي بتسجيل تحذير عندما يفتقر رمز النسخة المتفرعة إلى صلاحية الكتابة).

## Dart API

تُرجع `scanProject` الخريطة، ويوفّر `AtlasView` قوائم محددة الأنواع للقراءة فقط لاختبارات وحدة البنية المعمارية. انظر [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart).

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

## التغطية ليست الدقة

تُعرض التغطية لكل فئة بصيغة **المحلول من الإجمالي**: كم من العناصر التي رأتها الأداة استطاعت حلّها أيضًا. لا توجد نسبة مئوية إجمالية مدمجة. ويُسرد التنقل غير المحلول صراحةً، ولا يُحذف بصمت أبدًا.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="طريقة عرض التغطية تعرض أشرطة المحلول من الإجمالي لكل فئة وروابط غير محلولة صريحة مع مراجع file:line" width="760">
</p>

### ما تشمله التغطية

- ملفات Dart ضمن `lib/` (باستثناء `*.g.dart` و`*.freezed.dart` و`lib/l10n`).
- `pubspec.yaml` وملفات الترجمة وإعدادات منصات Android وiOS وmacOS.
- إيداع git والعنوان البعيد وأعداد التغييرات السنوية عند وجود المشروع داخل مستودع.

غير مشمول: المسارات وعناوين URL المحسوبة أثناء التشغيل، والكود الأصلي، والكود المولَّد، والحزم خارج المجلد المفحوص. في مساحة العمل تحصل كل حزمة على خريطتها الخاصة ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### الدقة المقيسة

قيست مقارنةً بمفاتيح إجابة كُتبت يدويًا من المصدر («المعثور عليه» = الاسترجاع recall، «الصحيح» = الإحكام precision):

| الفئة | 3 تطبيقات بتوجيه غير معتاد (المعثور عليه) | (الصحيح) | 9 تطبيقات تطوير (المعثور عليه) | (الصحيح) |
| --- | :---: | :---: | :---: | :---: |
| الشاشات | 90% | 88% | 99% | 98% |
| روابط الصفحات | 50% | 90% | 98% | 97% |
| استدعاءات API | 90% | 95% | 97% | 93% |
| الحالة | 70% | 90% | 100% | 100% |
| البيانات المحفوظة | 81% | 94% | 98% | 89% |
| مربعات الحوار والرسائل | 83% | 73% | 89% | 99% |

ثم اختبار أعمى ثانٍ على 5 تطبيقات أخرى لها طرقها الخاصة في فتح الصفحات (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). كُتب مفتاح الإجابة قبل الفحص الأول من عيّنة عشوائية من المواضع في كل تطبيق، لذلك يقيس ما يُعثر عليه فقط:

| الفئة | الفحص الأول (المعثور عليه) | بعد الإصلاحات (المعثور عليه) |
| --- | :---: | :---: |
| روابط الصفحات | 44% (26 من 59) | 88% (52 من 59) |
| الحالة | 76% (45 من 59) | 100% (59 من 59) |

بعد الإصلاحات قُرئ 60 رابط صفحة عشوائيًا يدويًا: كان 58 منها صحيحًا، ويسمّي 2 منها صفحة التحميل التي تظهر قبل الصفحة الفعلية. وهناك 4 روابط خاطئة أخرى معروفة في تطبيق واحد. ما لم يُعثر عليه مذكور في [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md). إذا كان تطبيقك يفتح الصفحات بطريقة لا تراها الخريطة، [فأخبرنا](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

كانت التطبيقات الثلاثة غير مرئية للأداة عند القياس الأول (عُثر على 67% من الشاشات و27% من روابط الصفحات)؛ وأُجريت إصلاحات بعد ذلك، فلم تعد اختبارًا أعمى. كانت البيانات المحفوظة صحيحة بنسبة 93% قبل دعم HydratedBloc (12 موضعًا من HydratedBloc عُثر عليها حديثًا في أحد التطبيقات غائبة عن مفتاح إجابته الأقدم).

## الخصوصية ونموذج الأدلة

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="نموذج الثقة في flutter_atlas القائم على الأدلة أولًا: دليل file:line إلزامي، وثغرات unres صريحة، وتغطية لكل فئة، وضمانات للمدخلات غير الموثوقة، وCSP صارمة دون اتصال، وحدود خصوصية محلية فقط" width="840">
</p>

تبقى عمليات الفحص والتقارير على جهازك. لا ترسل الأداة أي طلبات عبر الشبكة ولا أي بيانات قياس عن بُعد. يستمع `serve` على `127.0.0.1` فقط.

قبل مشاركة `atlas.json` أو `atlas.html`، انتبه إلى أنهما يتضمنان معرّفات ونصوصًا وعناوين من الكود، وأن `atlas.html` يتضمن أيضًا مسار المشروع عند إنشائه مع `projectRoot`. وأداة الذكاء الاصطناعي المتصلة عبر `mcp` ترسل ما تقرؤه إلى مزوّد تلك الأداة.

## يعمل جيدًا مع LOGSPY

يقرأ flutter_atlas الكود. ويعرض [LOGSPY](https://pub.dev/packages/logspy) التطبيق أثناء تشغيله: السجل والأخطاء وطلبات الشبكة والتنقل. لكليهما خادم MCP، فيمكن للوكيل أن يرى طلبًا فاشلًا في LOGSPY ثم يبحث هنا عن الكود الذي يرسله.

## لمعرفة المزيد

| المستند | ما يتناوله |
| --- | --- |
| [قواعد سلامة الكود](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | القواعد الثابتة الخمس والثلاثون كلها ودرجات خطورتها ومتى تبقى كل منها صامتة. |
| [إعداد الذكاء الاصطناعي &amp; MCP](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | مقتطفات إعدادات لـ Claude وCodex وAntigravity وCursor وCopilot وGemini CLI &amp; OpenCode. |
| [البنية](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | مراحل الفحص ووظيفة كل وحدة. |
| [مخطط بيانات الخريطة](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | صيغة `atlas.json` كاملةً (المخطط 1). |
| [مساحات العمل](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | دعم `pub workspace:` متعددة الحزم وMelos. |
| [الأهداف &amp; التصميم](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | الأسئلة التي يجيب عنها التقرير وقواعد تصميم UI. |
| [الترجمات](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | كيفية إصلاح ترجمة أو إضافة لغة إلى التقرير وملف README. |
| [خارطة الطريق](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | ما صدر وما هو مخطط له لاحقًا. |
| [مقال: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | ما حدث عندما استخدم وكيل الخريطة، وما يفوت الفاحص في تطبيقات لم يرها من قبل (بالإنجليزية). |
| [منشور LinkedIn عن flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | مقدمة قصيرة مع صور، بالفارسية والإنجليزية. |
| [سجل التغييرات](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | تاريخ الإصدارات. |

## أسئلة وأفكار

افتح [بلاغًا](https://github.com/alisinaee/flutter_atlas/issues) على GitHub. إذا ساعدك `flutter_atlas` على فهم قاعدة كود Flutter أو تنظيفها، فإن إعجابًا على [pub.dev](https://pub.dev/packages/flutter_atlas) أو نجمة على [GitHub](https://github.com/alisinaee/flutter_atlas) يساعدان الآخرين على العثور عليه.

## المؤلف

أنشأه ويتولى صيانته **Ali Sinaee** — مطوّر Flutter أول &amp; هندسة وكلاء الذكاء الاصطناعي (`MCP` وClaude Code وCodex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## الترخيص

MIT © 2026-الحاضر [Ali Sinaee](https://alisinaee.github.io). انظر [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE).

</div>
