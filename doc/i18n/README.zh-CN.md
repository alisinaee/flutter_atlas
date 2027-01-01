<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>为你的 AI 编程代理提供一份 Flutter 应用地图。</b><br>
  页面、导航、状态、API 调用和存储，每项都附有能证明它的文件和行号。
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <b>简体中文</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> 本文是 [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md) 的翻译。如有出入，以英文版为准。

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="pub 版本"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="pub 积分"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="一个代理询问用户如何从 Lichess 应用的 Home 到达 Puzzle history：navigation_graph 工具分两步回答，先从 HomeTabScreen 到 following_carousel.dart 第 84 行的 UserOrProfileScreen，再仅在 entry.puzzles 不为 null 时，经 user_activity.dart 第 159 行到达 PuzzleHistoryScreen。" width="760">
</p>

<p align="center">这些路径、文件和行号是该工具对开源 <a href="https://github.com/lichess-org/mobile">Lichess 应用</a> 的真实回答（543 个文件，100 个页面）。</p>

在你的 Flutter 项目中：

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

需要 Dart 3.11 或更高版本。它只读取你的代码，不运行、不构建、不修改代码，也不发出任何网络请求。

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">试用在线演示</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">文档</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">告诉我们它遗漏了什么</a></b>
</p>

## 你的代理可以询问的问题

| 问题 | 工具 |
| --- | --- |
| 用户如何从此页面到达那个页面？ | `navigation_graph` |
| 这个按钮会到达哪个页面、状态和请求？ | `trace_links` |
| 哪些文件和页面使用了这个文件？ | `impact_of_file` |
| 这个文件里有什么？ | `find_by_file` |
| 这个端点、存储键或页面在哪里？ | `search_map` |
| 扫描器无法解析的内容有哪些？ | `list_gaps` |
| 给我看那个回答背后的代码行。 | `get_evidence` |

共有 15 个工具。它们只读取项目，从不修改你的代码。服务器在首次使用时扫描；文件在扫描后发生变化时，回答会标记为 `stale`（已过期）；无法解析的内容会列出来，而不是靠猜测。

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="flutter_atlas：15 个工具的 stdio MCP 服务器工作流，支持 7 种 AI 编程编辑器，包含 10 个查询工具、2 个诊断/校验工具和 3 个本地维护工具" width="840">
</p>

它适用于 Claude Code、Codex、Cursor、带 Copilot 的 VS Code、Gemini CLI、Antigravity 和 OpenCode。各自的设置见 [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md)。插件文件夹为 `ai/`。

## 为你准备的同一份地图

`flutter_atlas scan --open` 生成一个离线 HTML 文件。`flutter_atlas serve` 在 `http://127.0.0.1:4040` 中显示它，并在你的代码变化时重新加载。将 `.flutter_atlas/` 添加到你的 `.gitignore`。

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="Lichess Mobile 上的离线 HTML 报告，依次浏览仪表盘、应用地图、API 浏览器、文本、图表和健康发现项" width="760">
</p>

点击任意截图，即可在在线演示中打开该视图。

### 仪表盘、应用地图和用户流程

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Lichess Mobile 上的仪表盘概览，包含 KPI 指标、可搜索的功能明细和健康摘要。" width="100%"></a><br><b>仪表盘概览</b><br>KPI、可搜索的功能卡片、健康摘要，以及基于 <code>file:line</code> 证据的快速跳转。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="按类别的从起点到终点应用地图，以列模式显示功能、路由标记、连线和摘要面板。" width="100%"></a><br><b>分类应用地图（从起点 &rarr; 终点）</b><br>可在图、列和列表模式之间切换。查看入口点、未关联功能和代码依赖。</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="电商商店的用户流程线框视图，已选中用户资料，显示条件和由代码生成的线框。" width="100%"></a><br><b>用户流程 &amp; 页面线框</b><br>由代码合成的线框，带有条件守卫（<code>if state is UserLogged</code>）、传入连线和追踪控件。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="操作时序图，追踪一次点击从控件到 Riverpod 控制器、仓库和 POST API 调用的过程。" width="100%"></a><br><b>操作 &amp; 调用时序</b><br>将按钮点击从控件 &rarr; 状态持有者 &rarr; 仓库 &rarr; HTTP/存储调用，以内联时序图的形式展示。</td>
  </tr>
</table>

### Swagger API 浏览器、状态、存储和文本

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Swagger 风格的 API 浏览器，显示端点、请求头、查询参数、DTO 模式和示例 JSON。" width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>REST、WS、Firestore &amp; Supabase 调用、<code>@JsonKey</code> 线上名称、DTO 模型、示例 JSON &amp; OpenAPI 导出。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="状态管理视图，显示 PuzzleController Riverpod Notifier 方法与 state.copyWith 变更的映射。" width="100%"></a><br><b>状态管理检查器</b><br>Riverpod、Bloc、Cubit、Signals、Hooks、Redux &amp; 等 &mdash; 将方法映射到状态变更，并高亮显示错误状态。</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="存储与模型表格，列出 SharedPreferences 和数据库键，并附精确的读写调用位置。" width="100%"></a><br><b>存储 &amp; 数据键</b><br>审计 SharedPreferences、SecureStorage、Hive、Drift、sqflite、Isar、ObjectBox &amp; HydratedBloc 中的读取、写入和删除位置。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="RTL 与 LTR 文本工作台，比较本地化键与硬编码字符串。" width="100%"></a><br><b>文本工作台（RTL/LTR）</b><br>ARB、Slang、<code>easy_localization</code>（YAML/CSV）&amp; GetX 键与硬编码 UI 文案并列显示，并带有键复制 &amp; 筛选。</td>
  </tr>
</table>

### 内联工程图表与精确的健康规则

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="内联工程图表，显示带内联详情栏的导航图。" width="100%"></a><br><b>8 个内联工程图表</b><br>上下文、层、矩阵、类、热点、导航、时序 &amp; 状态 &mdash; 检查，且不丢失流程。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="健康发现项视图，列出 35 条静态规则，带严重程度筛选和证据链接。" width="100%"></a><br><b>35 条健康规则 &amp; SARIF 2.1.0</b><br>路由、生命周期、深层链接、密钥、<code>deny_imports</code>、循环依赖、基线 &amp; GitHub Code Scanning。</td>
  </tr>
</table>

还包括：**路由**（Navigator、`go_router`、`auto_route`、GetX、Fluro、Beamer、Routemaster、Qlevar）、**工作区**（`pub workspace:` / Melos）、**自定义声明式报告页面**、**深色/浅色/跟随系统主题**、**`⌘K` 快速搜索**，以及**支持 11 种语言的报告**，阿拉伯语和波斯语从右到左排列。

## flutter_atlas 与其他工具的比较

| 能力 | flutter_atlas | `dart analyze` | Flutter DevTools | 手动文档 / Mermaid | AI 逐个 grep 文件 |
| --- | :---: | :---: | :---: | :---: | :---: |
| 全应用页面、导航 &amp; 流程地图 | ✓ | – | 仅运行时 | 很快过时 | 部分 / 猜测 |
| Swagger API 浏览器 &amp; OpenAPI 3.1 导出 | ✓ | – | 仅网络 | 手动 | 部分 |
| 每个事实都有 `file:line` 证据支撑 | ✓ | 诊断 | – | 手动 | 幻觉风险 |
| 无需构建、无需运行应用即可离线工作 | ✓ | ✓ | 需要运行 | ✓ | ✓ |
| 按类别的覆盖率 &amp; 未解析的缺口 | ✓ | – | – | – | – |
| 面向 AI 代理的 15 个工具只读 MCP 服务器 | ✓ | – | – | – | – |

## 命令

| 命令 | 作用 |
| --- | --- |
| `scan [path] [--out dir] [--json]` | 写入 `.flutter_atlas/atlas.json` 和 `atlas.html`，并打印摘要。`--languages en,fa` 限制语言。`--workspace` 扫描工作区中的每个 Flutter 包。 |
| `open [path] [--file lib/x.dart] [--out dir]` | 打开报告，可选择直接跳转到某个文件。 |
| `check [path] [--fail-on bug\|risk\|note]` | 退出码 0 表示无问题，1 表示有发现项，2 表示错误。另有 `--json`、`--format github\|sarif`、`--baseline file`、`--write-baseline`。 |
| `explain <file:line> [--json]` | 显示扫描器对某一行调用的识别结果，以及在漏检时应配置哪个适配器。 |
| `inspect <kind> [id] [--json]` | 打印已保存的地图项：`screens`、`state`、`api`、`storage`、`models`、`overlays`、`packages`、`files`、`findings`、`gaps`。 |
| `validate [--json]` | 检查 `flutter_atlas.yaml`、覆盖配置和自定义页面。存在问题时退出码为 1。 |
| `render [--out dir]` | 从已保存的地图重新渲染 `atlas.html`，不重新扫描。也支持 `--languages`。 |
| `export [--out file]` | 将应用的 HTTP 调用导出为 OpenAPI 3.1 JSON（`--format openapi`）。 |
| `diff <old.json> [new.json] [--markdown]` | 显示两次扫描之间的变化。未指定 `new.json` 时，扫描当前文件夹。 |
| `serve [path] [--port n]` | 在 `127.0.0.1` 上提供本地预览（默认端口 `4040`），代码或配置变化时自动重新加载。 |
| `mcp [path]` | 面向 AI 编程代理的只读 stdio MCP 服务器，提供 15 个工具。 |
| `init-ai [path] [--tool name] [--write]` | 为 AI 编程工具生成 MCP 配置和技能设置。除非指定 `--write`，否则直接打印。 |

`explain` 和 `inspect` 作用于当前文件夹；若要指定其他文件夹，请传入 `--project path`。若要查看完整错误详情，可在任意命令后添加 `--verbose`。

## 配置、覆盖与 CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="flutter_atlas 配置、非破坏性项目层、证据漂移检查器、基线 CI 门禁、SARIF 2.1.0、OpenAPI 3.1 以及 GitHub Action" width="840">
</p>

可在项目根目录中添加可选的 `flutter_atlas.yaml`，使扫描器适配自定义辅助函数、强制执行架构限制，并自定义报告布局：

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

`route_kind` 是 `push`、`replace`、`reset` 或 `modal`。`method_arg` 可以改为固定的 `method: POST`；`body_arg` 和 `query_arg` 为可选。`op` 为 `read`、`write` 或 `delete`。`from` 和 `to` 接受一个层、`area:<name>`、`package:<name>` 或路径模式。

两个项目层文件都是可选的，且可提交到 git。`atlas.json` 不会因它们而改变：

- `flutter_atlas/overrides.json` 修正或添加事实（每项都有原因和已验证的 `file:line`），并抑制错误的发现项。报告会明确标注每一项覆盖。
- `flutter_atlas/views/<id>.json` 添加自定义声明式报告页面（KPI、Markdown、表格、端点列表、文件列表、流程图、卡片），在严格的离线 CSP 下渲染。

格式和示例见 [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md)。编辑后运行 `flutter_atlas validate`。

### 报告语言

如果浏览器语言是下列之一，报告会以该语言打开：英语、简体中文、西班牙语、葡萄牙语（巴西）、法语、德语、俄语、日语、韩语、阿拉伯语或波斯语。可在侧边栏底部更改，也可用 `atlas.html?lang=fa` 链接到某种语言。名称、路径、应用文本和健康发现项保持扫描时的原样。`--languages` 是另一项设置：它限制报告包含应用的哪些翻译。

### 在 CI 中使用

`check --format sarif` 为代码扫描写入 SARIF 2.1.0（包含所有不在基线中的发现项；退出码遵循 `--fail-on`）。`export --format openapi [--out file]` 将应用发出的 HTTP 调用写为 OpenAPI 3.1。

#### 基线

`check --write-baseline` 将当前发现项记录在 `flutter_atlas_baseline.json` 中。随后 `check --baseline flutter_atlas_baseline.json` 仅在出现新的发现项时失败。条目按规则、文件和对象匹配（从不使用行号），因此移动代码不会触发误报失败。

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

发现项会显示为注释。设置 `comment: 'true'` 后，该 Action 还会扫描基准提交，并维护一条 PR 差异评论（如果 fork 的令牌缺少写权限，则只记录警告）。

## Dart API

`scanProject` 返回地图，`AtlasView` 提供类型化的只读列表，用于架构单元测试。参见 [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart)。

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

## 覆盖率不等于准确率

覆盖率按类别报告为 **已解析 / 总数**：即工具看到的项目中，有多少是它也能够解析的。不提供综合总百分比。未解析的导航会被明确列出，绝不悄悄丢弃。

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="覆盖视图，显示每个类别的已解析/总数条形图，以及带 file:line 引用的明确未解析链接。" width="760">
</p>

### 覆盖范围

- `lib/` 下的 Dart 文件（不包括 `*.g.dart`、`*.freezed.dart` 和 `lib/l10n`）。
- `pubspec.yaml`、翻译文件，以及 Android、iOS 和 macOS 平台设置。
- 在仓库内时，记录 Git 提交、远程地址和每年的变更次数。

未涵盖：运行时计算的路由/URL、原生代码、生成的代码，以及扫描文件夹之外的包。在工作区中，每个包都有自己的地图（[doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)）。

### 测量的准确率

与源码中手写的标准答案进行比较（“已找到”为召回率，“正确”为精确率）。

| 类别 | 3 个路由不寻常的应用（已找到） | （正确） | 9 个开发应用（已找到） | （正确） |
| --- | :---: | :---: | :---: | :---: |
| 页面 | 90% | 88% | 99% | 98% |
| 页面链接 | 50% | 90% | 98% | 97% |
| API 调用 | 90% | 95% | 97% | 93% |
| 状态 | 70% | 90% | 100% | 100% |
| 已保存的数据 | 81% | 94% | 98% | 89% |
| 对话框与消息 | 83% | 73% | 89% | 99% |

随后又对另外 5 个以各自方式打开页面的应用（LocalSend, Namida, ServerBox, Open Food Facts, Thunder）做了第二次盲测。标准答案在首次扫描之前写成，取自每个应用中随机抽取的位置，因此只衡量“已找到”的比例：

| 类别 | 首次扫描（已找到） | 修复后（已找到） |
| --- | :---: | :---: |
| 页面链接 | 44%（59 个中的 26 个） | 88%（59 个中的 52 个） |
| 状态 | 76%（59 个中的 45 个） | 100%（59 个中的 59 个） |

修复后，人工核对了 60 个随机抽取的页面链接：58 个正确，2 个指向真实页面之前显示的加载页。另外已知某个应用中还有 4 个错误链接。未找到的内容列在 [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md) 中。如果你的应用打开页面的方式地图无法识别，请[告诉我们](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml)。

这 3 个应用在首次测量时是未见过的测试集（页面 67%，页面链接 27% 已找到）；此后进行了修复，因此它们已不再是盲测。在支持 HydratedBloc 之前，已保存的数据正确率为 93%（某个应用中新找到的 12 个 HydratedBloc 位置不在其较早的标准答案中）。

## 隐私与证据模型

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="flutter_atlas 以证据为先的信任模型：强制的 file:line 证据、明确的 unres 缺口、按类别的覆盖率、不可信输入防护、严格的离线 CSP，以及仅限本地的隐私边界。" width="840">
</p>

扫描与报告保留在你的机器上。该工具不发出任何网络请求，也不发送遥测数据。`serve` 仅监听 `127.0.0.1`。

在分享 `atlas.json` 或 `atlas.html` 之前请注意，它们包含你代码中的标识符、文本和地址；在使用 `projectRoot` 渲染时，`atlas.html` 还包含项目路径。通过 `mcp` 连接的 AI 工具会将其读取的内容发送给该工具的提供方。

## 与 LOGSPY 搭配使用

flutter_atlas 读取你的代码。[LOGSPY](https://pub.dev/packages/logspy) 显示正在运行的应用：控制台、错误、网络请求和导航。两者都有 MCP 服务器，因此智能体可以在 LOGSPY 中看到失败的请求，再到这里查找发送该请求的代码。

## 了解更多

| 文档 | 涵盖内容 |
| --- | --- |
| [健康规则](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | 全部 35 条静态规则、严重程度，以及每条规则何时保持静默。 |
| [AI &amp; MCP 设置](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Claude、Codex、Antigravity、Cursor、Copilot、Gemini CLI &amp; OpenCode 的配置片段。 |
| [架构](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | 扫描流程以及每个模块的作用。 |
| [地图结构](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | 完整的 `atlas.json` 格式（schema 1）。 |
| [工作区](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | 多包 `pub workspace:` 和 Melos 支持。 |
| [目标 &amp; 设计](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | 报告回答的问题以及 UI 设计规则。 |
| [翻译](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | 如何修正翻译，或在报告和 README 中添加语言。 |
| [路线图](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | 已发布的内容和下一步计划。 |
| [文章: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | 智能体使用地图后的结果，以及扫描器在从未见过的应用中会遗漏什么（英文）。 |
| [介绍 flutter_atlas 的 LinkedIn 帖子](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | 带图片的简短介绍（波斯语和英语）。 |
| [更新日志](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | 发布历史。 |

## 问题与建议

在 GitHub 上打开 [议题](https://github.com/alisinaee/flutter_atlas/issues)。如果 `flutter_atlas` 帮助你理解或整理了 Flutter 代码库，请在 [pub.dev](https://pub.dev/packages/flutter_atlas) 上点赞，或在 [GitHub](https://github.com/alisinaee/flutter_atlas) 上加星，这有助于他人找到它。

## 作者

由 **Ali Sinaee** 创建并维护 — 高级 Flutter 开发者 &amp; AI 代理工程（`MCP`、Claude Code、Codex）。

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## 许可证

MIT © 2026 年至今 [Ali Sinaee](https://alisinaee.github.io)。参见 [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE)。
