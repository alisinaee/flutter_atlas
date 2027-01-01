<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>AI コーディングエージェントに、Flutter アプリのマップを与えます。</b><br>
  画面、ナビゲーション、状態、API 呼び出し、ストレージを、それを裏付けるファイルと行番号つきで示します。
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.de.md">Deutsch</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <b>日本語</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> これは [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md) の翻訳です。内容が異なる場合は英語版が正となります。

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="pub バージョン"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="pub ポイント"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="AI エージェントに Lichess アプリでホームから Puzzle history への経路を尋ねると、navigation_graph ツールは、following_carousel.dart の 84 行目で HomeTabScreen から UserOrProfileScreen へ、entry.puzzles が null でない場合に限り user_activity.dart の 159 行目で PuzzleHistoryScreen へ進む 2 ステップの経路として答えます。" width="760">
</p>

<p align="center">この経路、ファイル、行番号は、オープンソースの <a href="https://github.com/lichess-org/mobile">Lichess アプリ</a>（543 ファイル、100 画面）に対するツールの実際の回答です。</p>

Flutter プロジェクトで:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Dart 3.11 以降が必要です。コードを実行、ビルド、変更せずに読み取り、ネットワーク通信は行いません。

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">ライブデモを試す</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">ドキュメント</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">見逃したものを報告</a></b>
</p>

## エージェントに聞けること

| 質問 | ツール |
| --- | --- |
| ある画面から別の画面へ、ユーザーはどう移動しますか？ | `navigation_graph` |
| このボタンは、どの画面、状態、リクエストにつながりますか？ | `trace_links` |
| どのファイルと画面がこのファイルを使っていますか？ | `impact_of_file` |
| このファイルには何がありますか？ | `find_by_file` |
| このエンドポイント、ストレージキー、画面はどこにありますか？ | `search_map` |
| スキャナーが解決できなかったものは何ですか？ | `list_gaps` |
| その回答の根拠となる行を見せてください。 | `get_evidence` |

ツールは 15 個あります。プロジェクトを読み取るだけで、コードは編集しません。サーバーは初回利用時にスキャンし、スキャン後にファイルが変わった回答には `stale` を付けます。推測する代わりに、解決できなかった項目を一覧にします。

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="flutter_atlas: 15 ツールの stdio MCP サーバー。7 つの AI コーディングエディターに対応し、10 個のクエリツール、2 個の診断・検証ツール、3 個のローカル保守ツールを備えます。" width="840">
</p>

Claude Code、Codex、Cursor、Copilot 付き VS Code、Gemini CLI、Antigravity、OpenCode で使えます。各ツールの設定は [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) にあります。プラグインフォルダーは `ai/` です。

## 人が見るための同じマップ

`flutter_atlas scan --open` は、オフラインで開ける HTML ファイルを 1 つ書き出します。`flutter_atlas serve` はそれを `http://127.0.0.1:4040` で表示し、コードが変わると再読み込みします。`.flutter_atlas/` を `.gitignore` に追加してください。

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="Lichess Mobile のオフライン HTML レポート。ダッシュボード、アプリマップ、API エクスプローラー、テキスト、図、健全性の指摘を順に表示しています。" width="760">
</p>

スクリーンショットをクリックすると、ライブデモでその表示が開きます。

### ダッシュボード、アプリマップ、ユーザーフロー

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="KPI 指標、検索可能な機能の内訳、Lichess Mobile の健全性の概要を含むダッシュボード概要。" width="100%"></a><br><b>ダッシュボード概要</b><br>KPI、検索可能な機能カード、健全性の概要、<code>file:line</code> の根拠に裏付けられたクイックジャンプ。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="機能、ルートバッジ、エッジ、概要パネルを示す、列モードの開始から終了までのカテゴリ別アプリマップ。" width="100%"></a><br><b>カテゴリ別アプリマップ（開始 &rarr; 終了）</b><br>グラフ、列、リストの各モードを切り替えられます。エントリポイント、リンクのない機能、コードの依存関係を確認できます。</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="E-Commerce Shop でユーザープロファイルを選択し、条件とコードから生成したワイヤーフレームを示すユーザーフローの表示。" width="100%"></a><br><b>ユーザーフロー &amp; 画面のワイヤーフレーム</b><br>コードから合成したワイヤーフレームで、条件ガード（<code>if state is UserLogged</code>）、受信エッジ、トレース操作を備えます。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="ウィジェットから Riverpod コントローラー、リポジトリ、POST API 呼び出しまでのタップを追跡する、アクションのシーケンス図。" width="100%"></a><br><b>アクション &amp; 呼び出しシーケンス</b><br>ボタンのタップを、ウィジェット &rarr; 状態保持クラス &rarr; リポジトリ &rarr; HTTP / ストレージ呼び出しまで、インラインのシーケンス図で追います。</td>
  </tr>
</table>

### Swagger API エクスプローラー、状態、ストレージ、テキスト

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Swagger 形式の API エクスプローラー。エンドポイント、ヘッダー、クエリパラメータ、DTO スキーマ、例の JSON を表示しています。" width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>REST、WS、Firestore &amp; Supabase の呼び出し、<code>@JsonKey</code> のワイヤー名、DTO モデル、例の JSON &amp; OpenAPI エクスポート。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="PuzzleController（Riverpod Notifier）のメソッドを state.copyWith による状態変更に対応づけた、状態管理ビュー。" width="100%"></a><br><b>状態管理インスペクター</b><br>Riverpod、Bloc、Cubit、Signals、Hooks、Redux &amp; その他 &mdash; メソッドを状態の変更に対応づけ、エラー状態を強調表示します。</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="SharedPreferences とデータベースキーを、正確な読み取り・書き込みの呼び出し箇所とともに一覧する、保存先とモデルの表。" width="100%"></a><br><b>ストレージ &amp; データキー</b><br>SharedPreferences、SecureStorage、Hive、Drift、sqflite、Isar、ObjectBox &amp; HydratedBloc の読み取り・書き込み・削除箇所を監査します。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="RTL と LTR のテキストスタジオ。ローカライズされたキーとハードコードされた文字列を比較します。" width="100%"></a><br><b>テキストスタジオ（RTL/LTR）</b><br>ARB、Slang、<code>easy_localization</code>（YAML/CSV）&amp; GetX のキーを、ハードコードされた UI 文言と並べて表示し、キーのコピー &amp; フィルターを備えます。</td>
  </tr>
</table>

### インラインの設計図と、精度の高い健全性ルール

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="ナビゲーショングラフとインラインの詳細ストリップを表示する、インラインの設計図。" width="100%"></a><br><b>8 種類のインライン設計図</b><br>コンテキスト、レイヤー、マトリクス、クラス、ホットスポット、画面遷移、シーケンス &amp; 状態 &mdash; 流れを失わずに確認できます。</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="重大度フィルターと根拠リンクを備え、35 個の静的ルールを一覧する健全性の指摘ビュー。" width="100%"></a><br><b>35 の健全性ルール &amp; SARIF 2.1.0</b><br>ルート、ライフサイクル、ディープリンク、シークレット、<code>deny_imports</code>、循環、ベースライン &amp; GitHub Code Scanning。</td>
  </tr>
</table>

その他: **ルーティング**（Navigator、`go_router`、`auto_route`、GetX、Fluro、Beamer、Routemaster、Qlevar）、**ワークスペース**（`pub workspace:` / Melos）、**カスタムの宣言的レポートページ**、**ダーク / ライト / システムのテーマ**、**`⌘K` クイック検索**、そして **11 言語のレポート**（アラビア語とペルシア語は右から左）。

## flutter_atlas と他の方法の比較

| 機能 | flutter_atlas | `dart analyze` | Flutter DevTools | 手書きのドキュメント / Mermaid | AI によるファイル検索 |
| --- | :---: | :---: | :---: | :---: | :---: |
| アプリ全体の画面、ナビゲーション &amp; フローのマップ | ✓ | – | 実行時のみ | すぐに古くなる | 部分的 / 推測 |
| Swagger API エクスプローラー &amp; OpenAPI 3.1 エクスポート | ✓ | – | ネットワークのみ | 手作業 | 部分的 |
| すべての事実が `file:line` の根拠に裏付けられる | ✓ | 診断 | – | 手作業 | ハルシネーションのリスク |
| ビルドも起動中のアプリも不要で、オフラインで動作 | ✓ | ✓ | 実行が必要 | ✓ | ✓ |
| カテゴリごとのカバレッジ &amp; 未解決のギャップ | ✓ | – | – | – | – |
| AI エージェント向けの 15 ツールの読み取り専用 MCP サーバー | ✓ | – | – | – | – |

## コマンド

| コマンド | 内容 |
| --- | --- |
| `scan [path] [--out dir] [--json]` | `.flutter_atlas/atlas.json` と `atlas.html` を書き出し、概要を表示します。`--languages en,fa` は言語を絞り込みます。`--workspace` はワークスペースのすべての Flutter パッケージをスキャンします。 |
| `open [path] [--file lib/x.dart] [--out dir]` | レポートを開きます。必要に応じてファイルの位置まで直接移動します。 |
| `check [path] [--fail-on bug\|risk\|note]` | 終了コード: 0 は問題なし、1 は指摘あり、2 はエラーです。`--json`、`--format github\|sarif`、`--baseline file`、`--write-baseline` も使えます。 |
| `explain <file:line> [--json]` | スキャナーが呼び出しをどう解釈したかを 1 行で表示し、見逃された場合に設定すべきアダプターを示します。 |
| `inspect <kind> [id] [--json]` | 保存済みのマップ項目を表示します: `screens`、`state`、`api`、`storage`、`models`、`overlays`、`packages`、`files`、`findings`、`gaps`。 |
| `validate [--json]` | `flutter_atlas.yaml`、オーバーライド、カスタムページを確認します。問題があれば終了コード 1。 |
| `render [--out dir]` | 再スキャンせず、保存済みのマップから `atlas.html` を再描画します。ほかに `--languages` も使えます。 |
| `export [--out file]` | アプリの HTTP 呼び出しを OpenAPI 3.1 の JSON（`--format openapi`）として書き出します。 |
| `diff <old.json> [new.json] [--markdown]` | 2 回のスキャン間の変更点を表示します。`new.json` を指定しない場合は、現在のフォルダーをスキャンします。 |
| `serve [path] [--port n]` | `127.0.0.1` でローカルプレビューを提供します（既定のポートは `4040`）。コードや設定が変わると再読み込みされます。 |
| `mcp [path]` | AI コーディングエージェント向けの、読み取り専用の stdio MCP サーバー（15 ツール）。 |
| `init-ai [path] [--tool name] [--write]` | AI コーディングツール用の MCP 設定とスキルのセットアップを生成します。`--write` を指定しない限り表示します。 |

`explain` と `inspect` は現在のフォルダーで動作します。別のフォルダーは `--project path` で指定します。すべてのコマンドに `--verbose` を付けると、エラーの詳細をすべて表示します。

## 設定、オーバーライド、CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="flutter_atlas の設定、非破壊のプロジェクト層、根拠のずれチェッカー、ベースライン CI ゲート、SARIF 2.1.0、OpenAPI 3.1、GitHub Action" width="840">
</p>

スキャナーを独自のヘルパーに合わせたり、アーキテクチャの制約を強制したり、レポートのレイアウトを変えたりするには、プロジェクトルートに任意の `flutter_atlas.yaml` を置きます:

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

`route_kind` は `push`、`replace`、`reset`、`modal` のいずれかです。`method_arg` は固定の `method: POST` にもできます。`body_arg` と `query_arg` は任意です。`op` は `read`、`write`、`delete` のいずれかです。`from` と `to` は、層、`area:<name>`、`package:<name>`、またはパスのパターンを取ります。

どちらのプロジェクト層ファイルも任意で、git にコミットできます。`atlas.json` はこれらによって変わることはありません:

- `flutter_atlas/overrides.json` は事実を訂正または追加し（それぞれに理由と検証済みの `file:line` を付けます）、誤った指摘を抑制します。レポートはすべてのオーバーライドを明示的に表示します。
- `flutter_atlas/views/<id>.json` は、厳格なオフライン CSP の下で描画される、カスタムの宣言的レポートページ（KPI、Markdown、表、エンドポイント一覧、ファイル一覧、フローグラフ、カード）を追加します。

形式と例は [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md) にあります。編集後に `flutter_atlas validate` を実行してください。

### レポートの言語

レポートは、ブラウザーの言語が英語、簡体字中国語、スペイン語、ブラジル式ポルトガル語、フランス語、ドイツ語、ロシア語、日本語、韓国語、アラビア語、ペルシア語のいずれかであれば、その言語で開きます。変更はサイドバー下部で行うか、`atlas.html?lang=fa` でリンクを指定します。名前、パス、アプリのテキスト、健全性の指摘は、スキャンが書き出したままの内容です。`--languages` は別の設定で、レポートに含めるアプリの翻訳を絞り込みます。

### CI での利用

`check --format sarif` は、コードスキャン用に SARIF 2.1.0 を書き出します（ベースラインにないすべての指摘が対象。終了コードは `--fail-on` に従います）。`export --format openapi [--out file]` は、アプリが行う HTTP 呼び出しを OpenAPI 3.1 として書き出します。

#### ベースライン

`check --write-baseline` は現在の指摘を `flutter_atlas_baseline.json` に記録します。その後、`check --baseline flutter_atlas_baseline.json` は新しい指摘があった場合にのみ失敗します。エントリはルール、ファイル、対象で照合され（行番号では照合しません）、コードを移動しても誤った失敗は起きません。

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

指摘は注釈として表示されます。`comment: 'true'` を指定すると、アクションはベースコミットもスキャンし、PR の差分コメントを 1 つ維持します（フォークのトークンに書き込み権限がない場合は、警告のログのみを出します）。

## Dart API

`scanProject` はマップを返し、`AtlasView` はアーキテクチャの単体テスト向けに、型付きで読み取り専用のリストを公開します。[example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart) を参照してください。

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

## カバレッジは正確さを意味しません

カバレッジは、カテゴリごとに **解決数 / 総数** の形で報告されます。ツールが認識し、かつ解決もできた項目の数です。全体を合算したパーセンテージはありません。解決できなかった画面遷移は明示的に一覧され、黙って除外されることはありません。

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="カテゴリごとの解決数 / 総数のバーと、file:line の参照を付けた未解決リンクを表示するカバレッジビュー。" width="760">
</p>

### 対象範囲

- `lib/` 配下の Dart ファイル（`*.g.dart`、`*.freezed.dart`、`lib/l10n` を除く）。
- `pubspec.yaml`、翻訳ファイル、Android、iOS、macOS のプラットフォーム設定。
- リポジトリ内にある場合は、Git コミット、リモートアドレス、年間の変更数。

対象外: 実行時に計算されるルートや URL、ネイティブコード、生成コード、スキャン対象フォルダー外のパッケージ。ワークスペースでは、各パッケージが独自のマップを持ちます（[doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)）。

### 実測の精度

ソースから手作業で作成した正解データと比較した結果です（「見つけた」= 再現率、「正確」= 適合率）。

| カテゴリ | 特殊なルーティングを持つ 3 アプリ（見つけた） | （正確） | 開発用アプリ 9 件（見つけた） | （正確） |
| --- | :---: | :---: | :---: | :---: |
| 画面 | 90% | 88% | 99% | 98% |
| ページリンク | 50% | 90% | 98% | 97% |
| API 呼び出し | 90% | 95% | 97% | 93% |
| 状態 | 70% | 90% | 100% | 100% |
| 保存データ | 81% | 94% | 98% | 89% |
| ダイアログとメッセージ | 83% | 73% | 89% | 99% |

続いて、独自の方法でページを開く別の 5 アプリ（LocalSend, Namida, ServerBox, Open Food Facts, Thunder）で 2 回目のブラインドテストを行いました。正解データは最初のスキャンの前に、各アプリから無作為に選んだ箇所をもとに作成したため、測っているのは「見つけた」割合だけです。

| カテゴリ | 最初のスキャン（見つけた） | 修正後（見つけた） |
| --- | :---: | :---: |
| ページリンク | 44%（59 件中 26 件） | 88%（59 件中 52 件） |
| 状態 | 76%（59 件中 45 件） | 100%（59 件中 59 件） |

修正後、無作為に選んだ 60 件のページリンクを手作業で確認しました。58 件は正しく、2 件は本来のページの前に表示される読み込み中のページを指していました。このほか、1 つのアプリで 4 件の誤りがわかっています。見つからなかったものは [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md) にまとめています。マップが認識しない方法でページを開くアプリがあれば、[お知らせください](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml)。

3 つのアプリは、最初の計測時には未見でした（画面 67%、ページリンク 27% を発見）。その後に修正を加えたため、もうブラインドテストではありません。保存データは、HydratedBloc 対応の前は 93% 正確でした（1 アプリで新たに見つかった HydratedBloc の箇所 12 件は、古い正解データに含まれていません）。

## プライバシーと根拠のモデル

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="flutter_atlas の、根拠優先の信頼モデルです。必須のファイル:行の根拠、明示的な未解決ギャップ、カテゴリごとのカバレッジ、信頼できない入力への保護、厳格なオフライン CSP、ローカルのみのプライバシー境界を備えます。" width="840">
</p>

スキャンとレポートはお使いのマシンに留まります。このツールはネットワーク通信を行わず、テレメトリも送信しません。`serve` は `127.0.0.1` でのみ待ち受けます。

`atlas.json` または `atlas.html` を共有する前に、それらがコードから取った識別子、テキスト、アドレスを含むことに注意してください。`atlas.html` を `projectRoot` 付きで描画すると、プロジェクトのパスも含まれます。`mcp` 経由で接続された AI ツールは、読み取った内容をそのツールの提供元に送信します。

## LOGSPY と組み合わせる

flutter_atlas はコードを読み取ります。[LOGSPY](https://pub.dev/packages/logspy) は実行中のアプリのコンソール、エラー、ネットワーク通信、画面遷移を表示します。どちらにも MCP サーバーがあるため、エージェントは LOGSPY で失敗したリクエストを見つけ、それを送るコードをここで調べられます。

## 詳しく

| ドキュメント | 内容 |
| --- | --- |
| [コード健全性ルール](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | 静的ルール 35 件すべて、重大度、各ルールが指摘を出さない条件。 |
| [AI &amp; MCP のセットアップ](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Claude、Codex、Antigravity、Cursor、Copilot、Gemini CLI、&amp; OpenCode の設定スニペット。 |
| [アーキテクチャ](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | スキャンのパイプラインと、各モジュールの役割。 |
| [マップのスキーマ](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | 完全な `atlas.json` 形式（スキーマ 1）。 |
| [ワークスペース](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | 複数パッケージの `pub workspace:` と Melos のサポート。 |
| [ゴール &amp; 設計](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | レポートが答える問いと、UI の設計ルール。 |
| [翻訳](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | 翻訳を修正する方法、またはレポートと README に言語を追加する方法。 |
| [ロードマップ](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | リリース済みの内容と、次に計画している内容。 |
| [記事: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | エージェントがマップを使った結果と、初めて見るアプリでスキャナーが見落とすもの（英語）。 |
| [flutter_atlas についての LinkedIn 投稿](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | 画像付きの短い紹介（ペルシア語と英語）。 |
| [変更履歴](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | リリース履歴。 |

## 質問とアイデア

GitHub で [issue](https://github.com/alisinaee/flutter_atlas/issues) を開いてください。`flutter_atlas` が Flutter のコードベースの理解や整理に役立ったなら、[pub.dev](https://pub.dev/packages/flutter_atlas) への「いいね」や [GitHub](https://github.com/alisinaee/flutter_atlas) へのスターが、ほかの人がこれを見つける助けになります。

## 作者

**Ali Sinaee** が作成・保守しています — Senior Flutter Developer &amp; AI エージェント・エンジニアリング（`MCP`、Claude Code、Codex）。

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## ライセンス

MIT © 2026-present [Ali Sinaee](https://alisinaee.github.io)。[LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE) を参照してください。
