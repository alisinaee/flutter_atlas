<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>AI 코딩 에이전트에 Flutter 앱의 지도를 제공하세요.</b><br>
  화면, 내비게이션, 상태, API 호출, 저장소를 각각 이를 증명하는 파일과 줄과 함께 보여 줍니다.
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
  &middot; <b>한국어</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> 이 문서는 [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md)의 번역입니다. 내용이 다르면 영어판이 기준입니다.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="pub 버전"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="pub 점수"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="에이전트가 Lichess 앱에서 사용자가 Home에서 Puzzle history로 가는 방법을 묻습니다. navigation_graph 도구는 두 단계로 답합니다. following_carousel.dart 84번 줄의 HomeTabScreen에서 UserOrProfileScreen으로, 그다음 entry.puzzles가 null이 아닐 때만 user_activity.dart 159번 줄에서 PuzzleHistoryScreen으로 이동합니다." width="760">
</p>

<p align="center">경로, 파일, 줄은 오픈소스 <a href="https://github.com/lichess-org/mobile">Lichess 앱</a>(파일 543개, 화면 100개)에 대해 도구가 실제로 답한 결과입니다.</p>

Flutter 프로젝트에서:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Dart 3.11 이상이 필요합니다. 코드를 실행, 빌드, 수정하지 않고 읽으며 네트워크 요청도 하지 않습니다.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">라이브 데모 체험</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">문서</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">놓친 항목 알려 주기</a></b>
</p>

## 에이전트가 물을 수 있는 질문

| 질문 | 도구 |
| --- | --- |
| 사용자가 이 화면에서 저 화면으로 어떻게 이동하나요? | `navigation_graph` |
| 이 버튼은 어떤 화면, 상태, 요청에 도달하나요? | `trace_links` |
| 이 파일을 사용하는 파일과 화면은 무엇인가요? | `impact_of_file` |
| 이 파일에는 무엇이 있나요? | `find_by_file` |
| 이 엔드포인트, 저장소 키, 화면은 어디에 있나요? | `search_map` |
| 스캐너가 해석하지 못한 것은 무엇인가요? | `list_gaps` |
| 그 답의 근거 줄을 보여 주세요. | `get_evidence` |

도구는 15개입니다. 프로젝트를 읽기만 하고 코드는 수정하지 않습니다. 서버는 처음 사용할 때 스캔하며, 스캔 후 파일이 바뀌면 답변에 `stale` 표시를 붙이고, 추측하는 대신 해석하지 못한 항목을 나열합니다.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="flutter_atlas 도구 15개의 stdio MCP 서버 워크플로. AI 코딩 편집기 7종 지원, 조회 도구 10개, 진단/검증 도구 2개, 로컬 유지보수 도구 3개" width="840">
</p>

Claude Code, Codex, Cursor, Copilot을 사용하는 VS Code, Gemini CLI, Antigravity, OpenCode와 함께 동작합니다. 각 도구의 설정은 [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md)에 있습니다. 플러그인 폴더는 `ai/`입니다.

## 여러분을 위한 같은 지도

`flutter_atlas scan --open`는 오프라인 HTML 파일 하나를 씁니다. `flutter_atlas serve`는 이를 `http://127.0.0.1:4040`에서 보여 주고 코드가 바뀌면 다시 불러옵니다. `.gitignore`에 `.flutter_atlas/`를 추가하세요.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="Lichess Mobile에서 본 오프라인 HTML 보고서. 대시보드, 앱 맵, API 탐색기, 텍스트, 다이어그램, 상태 발견 항목을 살펴볼 수 있습니다." width="760">
</p>

스크린샷을 클릭하면 해당 보기가 라이브 데모에서 열립니다.

### 대시보드, 앱 맵, 사용자 흐름

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Lichess Mobile의 대시보드 개요. KPI 지표, 검색 가능한 기능 분류, 상태 요약을 보여 줍니다." width="100%"></a><br><b>대시보드 개요</b><br>KPI, 검색 가능한 기능 카드, 상태 요약, <code>file:line</code> 근거를 바탕으로 한 빠른 이동 링크.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="열 모드의 카테고리별 시작-끝 앱 맵. 기능, 라우트 배지, 연결선, 요약 패널을 보여 줍니다." width="100%"></a><br><b>카테고리별 앱 맵 (시작 &rarr; 끝)</b><br>그래프, 열, 목록 모드를 전환합니다. 진입점, 연결되지 않은 기능, 코드 의존성을 살펴볼 수 있습니다.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="E-Commerce Shop에서 User Profile을 선택한 사용자 흐름 와이어프레임 보기. 조건과 코드로 만든 와이어프레임을 보여 줍니다." width="100%"></a><br><b>사용자 흐름 &amp; 화면 와이어프레임</b><br>조건 가드(<code>if state is UserLogged</code>)가 있는 코드 생성 와이어프레임, 들어오는 연결, 추적 컨트롤.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="위젯에서 Riverpod 컨트롤러, 리포지토리, POST API 호출까지 탭을 추적하는 동작 시퀀스 다이어그램." width="100%"></a><br><b>동작 &amp; 호출 시퀀스</b><br>버튼 탭을 위젯 &rarr; 상태 보유 객체 &rarr; 리포지토리 &rarr; HTTP/저장소 호출 순으로 인라인 시퀀스 다이어그램에서 따라갑니다.</td>
  </tr>
</table>

### Swagger API 탐색기, 상태, 저장소, 텍스트

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="엔드포인트, 헤더, 쿼리 파라미터, DTO 스키마, 예제 JSON을 보여 주는 Swagger 스타일 API 탐색기." width="100%"></a><br><b>Swagger API &amp; OpenAPI 3.1</b><br>REST, WS, Firestore &amp; Supabase 호출, <code>@JsonKey</code> 와이어 이름, DTO 모델, 예제 JSON &amp; OpenAPI 내보내기.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="PuzzleController Riverpod Notifier 메서드를 state.copyWith 변경에 연결해 보여 주는 상태 관리 보기." width="100%"></a><br><b>상태 관리 검사기</b><br>Riverpod, Bloc, Cubit, Signals, Hooks, Redux &amp; 기타 &mdash; 메서드를 상태 변경에 연결하고 오류 상태를 강조합니다.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="SharedPreferences와 데이터베이스 키를 정확한 읽기/쓰기 호출 위치와 함께 보여 주는 저장소 및 모델 표." width="100%"></a><br><b>저장소 &amp; 데이터 키</b><br>SharedPreferences, SecureStorage, Hive, Drift, sqflite, Isar, ObjectBox &amp; HydratedBloc 전반의 읽기/쓰기/삭제 위치를 점검합니다.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="RTL 및 LTR 텍스트 스튜디오. 현지화 키와 하드코딩된 문자열을 비교합니다." width="100%"></a><br><b>텍스트 스튜디오 (RTL/LTR)</b><br>ARB, Slang, <code>easy_localization</code> (YAML/CSV) &amp; GetX 키를 하드코딩된 UI 문구와 나란히 보여 주며, 키 복사 &amp; 필터를 제공합니다.</td>
  </tr>
</table>

### 인라인 엔지니어링 다이어그램과 정밀 코드 상태 규칙

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="내비게이션 그래프와 인라인 상세 띠를 보여 주는 인라인 엔지니어링 다이어그램" width="100%"></a><br><b>인라인 엔지니어링 다이어그램 8개</b><br>컨텍스트, 레이어, 매트릭스, 클래스, 변경 집중 지점, 내비게이션, 시퀀스 &amp; 상태 &mdash; 흐름을 잃지 않고 살펴봅니다.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="심각도 필터와 근거 링크를 갖춘 정적 규칙 35개의 코드 상태 발견 항목 보기." width="100%"></a><br><b>코드 상태 규칙 35개 &amp; SARIF 2.1.0</b><br>라우트, 수명 주기, 딥 링크, 비밀 값, <code>deny_imports</code>, 순환 참조, 기준선 &amp; GitHub 코드 스캐닝.</td>
  </tr>
</table>

추가 지원: **라우팅**(Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **워크스페이스**(`pub workspace:` / Melos), **사용자 정의 선언형 보고서 페이지**, **밝게/어둡게/시스템 테마**, **`⌘K` 빠른 검색**, 그리고 **11개 언어 보고서**(아랍어와 페르시아어는 오른쪽에서 왼쪽 방향으로 표시).

## flutter_atlas 비교

| 기능 | flutter_atlas | `dart analyze` | Flutter DevTools | 수동 문서 / Mermaid | AI의 파일 grep |
| --- | :---: | :---: | :---: | :---: | :---: |
| 앱 전체 화면, 내비게이션 &amp; 흐름 맵 | ✓ | – | 런타임에서만 | 쉽게 오래됨 | 부분적 / 추측 |
| Swagger API 탐색기 &amp; OpenAPI 3.1 내보내기 | ✓ | – | 네트워크만 | 수동 | 부분적 |
| 모든 사실에 `file:line` 근거 뒷받침 | ✓ | 진단 | – | 수동 | 환각 위험 |
| 빌드나 앱 실행 없이 오프라인으로 동작 | ✓ | ✓ | 실행 필요 | ✓ | ✓ |
| 카테고리별 분석 범위 &amp; 미해석 공백 | ✓ | – | – | – | – |
| AI 에이전트를 위한 읽기 전용 MCP 서버, 도구 15개 | ✓ | – | – | – | – |

## 명령

| 명령 | 기능 |
| --- | --- |
| `scan [path] [--out dir] [--json]` | `.flutter_atlas/atlas.json`와 `atlas.html`를 작성하고 요약을 출력합니다. `--languages en,fa` 옵션으로 언어를 제한합니다. `--workspace`로 워크스페이스의 모든 Flutter 패키지를 스캔합니다. |
| `open [path] [--file lib/x.dart] [--out dir]` | 보고서를 열며, 필요하면 특정 파일로 바로 이동합니다. |
| `check [path] [--fail-on bug\|risk\|note]` | 종료 코드 0은 정상, 1은 발견 항목 있음, 2는 오류입니다. `--json`, `--format github\|sarif`, `--baseline file`, `--write-baseline`도 같은 종료 코드를 사용합니다. |
| `explain <file:line> [--json]` | 스캐너가 한 줄로 파악한 호출 내용과, 놓친 경우 설정할 어댑터를 보여 줍니다. |
| `inspect <kind> [id] [--json]` | 저장된 맵 항목 `screens`, `state`, `api`, `storage`, `models`, `overlays`, `packages`, `files`, `findings`, `gaps`을 출력합니다. |
| `validate [--json]` | `flutter_atlas.yaml`, 재정의, 사용자 정의 페이지를 점검합니다. 문제가 있으면 종료 코드 1을 반환합니다. |
| `render [--out dir]` | 다시 스캔하지 않고 저장된 맵에서 `atlas.html`을 다시 렌더링합니다. `--languages`도 사용할 수 있습니다. |
| `export [--out file]` | 앱의 HTTP 호출을 OpenAPI 3.1 JSON(`--format openapi`)으로 내보냅니다. |
| `diff <old.json> [new.json] [--markdown]` | 두 스캔 사이의 변경 사항을 보여 줍니다. `new.json`이 없으면 현재 폴더를 스캔합니다. |
| `serve [path] [--port n]` | 코드나 설정이 바뀔 때 다시 불러오는 `127.0.0.1`(기본 포트 `4040`)의 로컬 미리보기. |
| `mcp [path]` | AI 코딩 에이전트를 위한 도구 15개의 읽기 전용 stdio MCP 서버. |
| `init-ai [path] [--tool name] [--write]` | AI 코딩 도구용 MCP 설정과 스킬 설정을 생성합니다. `--write`를 지정하지 않으면 출력합니다. |

`explain`와 `inspect`는 현재 폴더에서 동작합니다. 다른 폴더는 `--project path`로 지정하세요. 전체 오류 세부 정보를 보려면 어떤 명령에든 `--verbose`를 추가하세요.

## 설정, 재정의, CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="flutter_atlas 설정, 비파괴 프로젝트 레이어, 근거 드리프트 검사기, 기준선 CI 게이트, SARIF 2.1.0, OpenAPI 3.1, GitHub Action" width="840">
</p>

프로젝트 루트에 있는 선택 파일 `flutter_atlas.yaml`로 사용자 정의 헬퍼에 맞추고, 아키텍처 제한을 적용하고, 보고서 레이아웃을 바꿀 수 있습니다:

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

`route_kind`은 `push`, `replace`, `reset` 또는 `modal`입니다. `method_arg`은 고정 `method: POST`일 수도 있습니다. `body_arg`와 `query_arg`는 선택 사항입니다. `op`는 `read`, `write` 또는 `delete`입니다. `from`와 `to`는 레이어, `area:<name>`, `package:<name>` 또는 경로 패턴을 받습니다.

두 프로젝트 레이어 파일은 모두 선택 사항이며 git에 커밋할 수 있습니다. `atlas.json` 자체는 이 파일 때문에 바뀌지 않습니다:

- `flutter_atlas/overrides.json`는 사실을 고치거나 추가하고(각각 이유와 검증된 `file:line`를 포함), 잘못된 발견 항목을 숨깁니다. 보고서는 모든 재정의를 투명하게 표시합니다.
- `flutter_atlas/views/<id>.json`는 사용자 정의 선언형 보고서 페이지(KPI, 마크다운, 표, 엔드포인트 목록, 파일 목록, 흐름 그래프, 카드)를 추가하며, 엄격한 오프라인 CSP 아래에서 렌더링됩니다.

형식과 예제는 [skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md)에 있습니다. 편집 후 `flutter_atlas validate`를 실행하세요.

### 보고서 언어

브라우저 언어가 영어, 중국어(간체), 스페인어, 포르투갈어(브라질), 프랑스어, 독일어, 러시아어, 일본어, 한국어, 아랍어, 페르시아어 중 하나이면 보고서가 그 언어로 열립니다. 사이드바 하단에서 바꾸거나 `atlas.html?lang=fa`로 특정 언어 링크를 만들 수 있습니다. 이름, 경로, 앱 텍스트, 코드 상태 발견 항목은 스캔이 기록한 그대로 유지됩니다. `--languages`는 별도의 설정으로, 보고서에 포함할 앱 번역의 범위를 제한합니다.

### CI에서 사용

`check --format sarif`는 코드 스캐닝용 SARIF 2.1.0을 작성합니다(기준선에 없는 모든 발견 항목, 종료 코드는 `--fail-on`를 따름). `export --format openapi [--out file]`는 앱의 HTTP 호출을 OpenAPI 3.1로 작성합니다.

#### 기준선

`check --write-baseline`는 오늘의 발견 항목을 `flutter_atlas_baseline.json`에 기록합니다. 그 뒤 `check --baseline flutter_atlas_baseline.json`는 새 항목에서만 실패합니다. 항목은 규칙, 파일, 대상으로 매칭되며(줄 번호는 사용하지 않음), 코드를 옮겨도 잘못된 실패가 생기지 않습니다.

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

발견 항목은 어노테이션으로 표시됩니다. `comment: 'true'`를 사용하면 액션이 기준 커밋도 스캔하고 PR 차이 댓글 하나를 유지 관리합니다(포크 토큰에 쓰기 권한이 없으면 경고만 기록).

## Dart API

`scanProject`는 맵을 반환하고 `AtlasView`는 아키텍처 단위 테스트를 위해 타입이 있는 읽기 전용 목록을 노출합니다. [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart)를 참고하세요.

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

## 분석 범위는 정확도가 아닙니다

분석 범위는 카테고리별로 **해석된 수 / 전체 수**로 보고합니다. 도구가 본 항목 중 해석할 수 있었던 개수입니다. 하나로 합친 전체 비율은 없습니다. 해석되지 않은 내비게이션은 명시적으로 나열하며 조용히 빼지 않습니다.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="카테고리별 해석 수/전체 수 막대와 file:line 참조가 있는 명시적 미해석 링크를 보여 주는 분석 범위 보기." width="760">
</p>

### 다루는 범위

- `lib/` 아래의 Dart 파일(`*.g.dart`, `*.freezed.dart`, `lib/l10n` 제외).
- `pubspec.yaml`, 번역 파일, Android, iOS, macOS 플랫폼 설정.
- 저장소 안에 있을 때의 Git 커밋, 원격 주소, 연간 변경 수.

다루지 않는 항목: 런타임에 계산되는 라우트/URL, 네이티브 코드, 생성된 코드, 스캔한 폴더 밖의 패키지. 워크스페이스에서는 각 패키지마다 별도 맵을 만듭니다([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### 측정된 정확도

소스에서 직접 만든 정답 목록과 비교해 측정했습니다(“찾음” = 재현율, “정확” = 정밀도).

| 카테고리 | 특이한 라우팅을 쓰는 앱 3개(찾음) | (정확) | 개발 앱 9개(찾음) | (정확) |
| --- | :---: | :---: | :---: | :---: |
| 화면 | 90% | 88% | 99% | 98% |
| 페이지 링크 | 50% | 90% | 98% | 97% |
| API 호출 | 90% | 95% | 97% | 93% |
| 상태 | 70% | 90% | 100% | 100% |
| 저장된 데이터 | 81% | 94% | 98% | 89% |
| 대화상자와 메시지 | 83% | 73% | 89% | 99% |

이어서 자체 방식으로 페이지를 여는 다른 앱 5개(LocalSend, Namida, ServerBox, Open Food Facts, Thunder)로 두 번째 블라인드 테스트를 했습니다. 정답 목록은 첫 스캔 전에 각 앱에서 무작위로 고른 위치로 만들었으므로 찾은 비율만 측정합니다.

| 카테고리 | 첫 스캔(찾음) | 수정 후(찾음) |
| --- | :---: | :---: |
| 페이지 링크 | 44%(59개 중 26개) | 88%(59개 중 52개) |
| 상태 | 76%(59개 중 45개) | 100%(59개 중 59개) |

수정 후 무작위로 고른 페이지 링크 60개를 직접 확인했습니다. 58개는 맞았고, 2개는 실제 페이지보다 먼저 표시되는 로딩 페이지를 가리켰습니다. 이 밖에 한 앱에서 잘못된 링크 4개가 알려져 있습니다. 찾지 못한 항목은 [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md)에 있습니다. 앱이 지도가 인식하지 못하는 방식으로 페이지를 연다면 [알려 주세요](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

이 3개 앱은 처음 측정할 때 보지 않은 상태였습니다(화면 67%, 페이지 링크 27% 찾음). 그 뒤 수정이 있었으므로 더 이상 블라인드 테스트가 아닙니다. HydratedBloc 지원 전에는 저장된 데이터가 93% 정확했습니다(한 앱에서 새로 찾은 HydratedBloc 위치 12곳은 이전 정답 목록에 없습니다).

## 개인정보 보호와 근거 모델

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="flutter_atlas의 근거 우선 신뢰 모델: 필수 file:line 근거, 명시적인 unres 공백, 카테고리별 분석 범위, 신뢰할 수 없는 입력 보호, 엄격한 오프라인 CSP, 로컬 전용 개인정보 경계." width="840">
</p>

스캔과 보고서는 사용자의 컴퓨터에만 남습니다. 도구는 네트워크 요청을 하지 않으며 텔레메트리를 보내지 않습니다. `serve`는 `127.0.0.1`에서만 수신 대기합니다.

`atlas.json` 또는 `atlas.html`를 공유하기 전에, 코드의 식별자, 텍스트, 주소가 포함된다는 점을 기억하세요. `projectRoot`로 렌더링하면 `atlas.html`에 프로젝트 경로도 포함됩니다. `mcp`로 연결된 AI 도구는 읽은 내용을 해당 도구의 제공자에게 보냅니다.

## LOGSPY와 함께 사용하기

flutter_atlas는 코드를 읽습니다. [LOGSPY](https://pub.dev/packages/logspy)는 실행 중인 앱의 콘솔, 오류, 네트워크 호출, 화면 이동을 보여 줍니다. 둘 다 MCP 서버가 있어서, 에이전트가 LOGSPY에서 실패한 요청을 보고 그 요청을 보내는 코드를 여기서 찾을 수 있습니다.

## 더 알아보기

| 문서 | 다루는 내용 |
| --- | --- |
| [코드 상태 규칙](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | 정적 규칙 35개 전체, 심각도, 각 규칙이 발견 항목을 내지 않는 경우. |
| [AI &amp; MCP 설정](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode용 설정 스니펫. |
| [아키텍처](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | 스캔 파이프라인과 각 모듈의 역할. |
| [맵 스키마](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | 전체 `atlas.json` 형식(스키마 1). |
| [워크스페이스](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | 여러 패키지 `pub workspace:` 및 Melos 지원. |
| [목표 &amp; 설계](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | 보고서가 답하는 질문과 UI 설계 규칙. |
| [번역](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | 보고서와 README의 번역을 고치거나 언어를 추가하는 방법. |
| [로드맵](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | 이미 출시된 기능과 다음에 계획된 기능. |
| [글: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | 에이전트가 맵을 사용했을 때의 결과와, 처음 보는 앱에서 스캐너가 놓치는 것(영어). |
| [flutter_atlas를 소개하는 LinkedIn 게시물](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | 이미지가 있는 짧은 소개(페르시아어와 영어). |
| [변경 기록](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | 릴리스 이력. |

## 질문과 아이디어

GitHub에서 [이슈](https://github.com/alisinaee/flutter_atlas/issues)를 열어 주세요. `flutter_atlas`가 Flutter 코드베이스를 이해하거나 정리하는 데 도움이 되었다면, [pub.dev](https://pub.dev/packages/flutter_atlas)의 좋아요나 [GitHub](https://github.com/alisinaee/flutter_atlas)의 스타가 다른 사람이 찾는 데 도움이 됩니다.

## 작성자

**Ali Sinaee**가 만들고 관리합니다 — 시니어 Flutter 개발자 &amp; AI 에이전트 엔지니어링(`MCP`, Claude Code, Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## 라이선스

MIT © 2026-present [Ali Sinaee](https://alisinaee.github.io). [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE)를 참고하세요.
