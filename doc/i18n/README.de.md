<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/flutter-atlas-wordmark.svg" alt="FLUTTER ATLAS" width="340">
</p>

<p align="center">
  <b>Gib deinem KI-Coding-Agenten eine Karte deiner Flutter-App.</b><br>
  Screens, Navigation, State, API-Aufrufe und Speicher, jeweils mit der Datei und Zeile, die es belegt.
</p>

<p align="center">
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/README.md">English</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.zh-CN.md">简体中文</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.es.md">Español</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.pt-BR.md">Português (Brasil)</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fr.md">Français</a>
  &middot; <b>Deutsch</b>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ru.md">Русский</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ja.md">日本語</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ko.md">한국어</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.ar.md">العربية</a>
  &middot; <a href="https://github.com/alisinaee/flutter_atlas/blob/main/doc/i18n/README.fa.md">فارسی</a>
</p>

> Dies ist eine Übersetzung der [README.md](https://github.com/alisinaee/flutter_atlas/blob/main/README.md). Bei Abweichungen gilt die englische Fassung.

<p align="center">
  <a href="https://pub.dev/packages/flutter_atlas"><img src="https://img.shields.io/pub/v/flutter_atlas?label=pub&color=8B5CF6" alt="pub-Version"></a>
  <a href="https://pub.dev/packages/flutter_atlas/score"><img src="https://img.shields.io/pub/points/flutter_atlas" alt="pub-Punkte"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml"><img src="https://github.com/alisinaee/flutter_atlas/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/agent-answer.gif" alt="Ein Agent fragt, wie ein Nutzer in der Lichess-App von Home zu Rätselverlauf kommt, und das Tool navigation_graph antwortet mit zwei Schritten: HomeTabScreen zu UserOrProfileScreen in following_carousel.dart Zeile 84 und dann zu PuzzleHistoryScreen in user_activity.dart Zeile 159, nur wenn entry.puzzles nicht null ist." width="760">
</p>

<p align="center">Der Pfad, die Dateien und Zeilen sind die echte Antwort des Tools für die Open-Source-<a href="https://github.com/lichess-org/mobile">Lichess-App</a> (543 Dateien, 100 Screens).</p>

In deinem Flutter-Projekt:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write  # or cursor, codex, ...
flutter_atlas scan --open                    # the same map, for you
```

Benötigt Dart 3.11 oder neuer. Es liest den Code, ohne ihn auszuführen, zu bauen oder zu ändern, und stellt keine Netzwerkanfragen.

<p align="center">
  <b><a href="https://alisinaee.github.io/flutter_atlas/">Live-Demo ausprobieren</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://alisinaee.github.io/flutter_atlas/docs/">Dokumentation</a></b>
  &nbsp;&middot;&nbsp;
  <b><a href="https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml">Melden, was es übersehen hat</a></b>
</p>

## Was dein Agent fragen kann

| Frage | Tool |
| --- | --- |
| Wie kommt ein Nutzer von diesem Screen zu jenem? | `navigation_graph` |
| Welcher Screen, welcher State und welche Anfrage erreicht diesen Button? | `trace_links` |
| Welche Dateien und Screens nutzen diese Datei? | `impact_of_file` |
| Was steht in dieser Datei? | `find_by_file` |
| Wo liegt dieser Endpunkt, dieser Speicher-Schlüssel oder dieser Screen? | `search_map` |
| Was konnte der Scanner nicht auflösen? | `list_gaps` |
| Zeig mir die Zeilen hinter dieser Antwort. | `get_evidence` |

Es gibt 15 Tools. Sie lesen das Projekt und ändern den Code nie. Der Server scannt beim ersten Aufruf, markiert Antworten `stale`, wenn sich Dateien nach dem Scan geändert haben, und listet auf, was er nicht auflösen konnte, statt zu raten.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/mcp-agent-workflow.svg" alt="flutter_atlas: 15-Tool-stdio-MCP-Server, Workflow für 7 KI-Coding-Editoren mit 10 Abfrage-Tools, 2 Diagnose-/Validierungs-Tools und 3 lokalen Wartungs-Tools" width="840">
</p>

Es funktioniert mit Claude Code, Codex, Cursor, VS Code mit Copilot, Gemini CLI, Antigravity und OpenCode. Die Einstellungen für jedes stehen in [doc/ai-setup.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md). Der Plugin-Ordner ist `ai/`.

## Dieselbe Karte für dich

`flutter_atlas scan --open` schreibt eine offline nutzbare HTML-Datei. `flutter_atlas serve` zeigt sie auf `http://127.0.0.1:4040` an und lädt neu, wenn sich dein Code ändert. Füge `.flutter_atlas/` zu deinem `.gitignore` hinzu.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/demo.gif" alt="Der offline HTML-Bericht auf Lichess Mobile, mit Dashboard, App-Karte, API-Explorer, Texten, Diagrammen und Befunden zur Code-Gesundheit" width="760">
</p>

Jeden Screenshot anklicken, um diese Ansicht in der Live-Demo zu öffnen.

### Dashboard, App-Karte und Nutzerflüsse

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=overview"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/dashboard.png" alt="Dashboard-Übersicht mit KPI-Kennzahlen, durchsuchbarer Feature-Aufschlüsselung und Zusammenfassung der Code-Gesundheit auf Lichess Mobile" width="100%"></a><br><b>Dashboard-Übersicht</b><br>KPIs, durchsuchbare Feature-Karten, Zusammenfassung der Code-Gesundheit und Schnellsprünge, abgesichert durch <code>file:line</code>-Belege.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=big"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/app-map.png" alt="Nach Kategorien gegliederte App-Karte von Start bis Ende in der Spalten-Ansicht mit Features, Routen-Badges, Kanten und Zusammenfassungsfeld" width="100%"></a><br><b>Nach Kategorien gegliederte App-Karte (Start &rarr; Ende)</b><br>Zwischen Graph-, Spalten- und Listen-Modus wechseln. Einstiegspunkte, Features ohne Verknüpfung und Code-Abhängigkeiten prüfen.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=shop&amp;tab=journey"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/user-flow.png" alt="Ansicht des Nutzerflusses im E-Commerce Shop mit ausgewähltem User Profile, mit Bedingungen und aus dem Code erstelltem Wireframe" width="100%"></a><br><b>Nutzerfluss &amp; Screen-Wireframes</b><br>Aus dem Code erzeugte Wireframes mit bedingten Schutzbedingungen (<code>if state is UserLogged</code>), eingehenden Kanten und Steuerelementen zur Nachverfolgung.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=flows"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/actions.png" alt="Sequenzdiagramm der Aktionen, das einen Tap vom Widget über den Riverpod-Controller und das Repository bis zum POST-API-Aufruf verfolgt" width="100%"></a><br><b>Aktionen &amp; Aufrufsequenzen</b><br>Verfolgt Button-Taps vom Widget &rarr; über State Holder &rarr; und Repository &rarr; bis zum HTTP- oder Speicher-Aufruf als eingebettete Sequenzdiagramme.</td>
  </tr>
</table>

### Swagger API-Explorer, State, Speicher und Texte

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=network"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/swagger-api.png" alt="Swagger-artiger API-Explorer mit Endpunkten, Headern, Query-Parametern, DTO-Schemas und Beispiel-JSON" width="100%"></a><br><b>Swagger-API &amp; OpenAPI 3.1</b><br>REST, WS, Firestore &amp; Supabase-Aufrufe, <code>@JsonKey</code> Übertragungsnamen, DTO-Modelle, Beispiel-JSON &amp; OpenAPI-Export.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=state"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/state.png" alt="Ansicht des State-Managements mit PuzzleController-Riverpod-Notifier-Methoden, zugeordnet zu state.copyWith-Mutationen" width="100%"></a><br><b>State-Management-Inspektor</b><br>Riverpod, Bloc, Cubit, Signals, Hooks, Redux und &amp; weitere &mdash; ordnen Methoden den State-Mutationen zu und heben Fehlerzustände hervor.</td>
  </tr>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=data"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/storage.png" alt="Tabelle für Speicher und Datenmodelle mit SharedPreferences- und Datenbank-Schlüsseln und den genauen Lese- und Schreibstellen" width="100%"></a><br><b>Speicher &amp; Datenschlüssel</b><br>Lese-, Schreib- und Löschstellen in SharedPreferences, SecureStorage, Hive, Drift, sqflite, Isar, ObjectBox und &amp; HydratedBloc prüfen.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=texts"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/texts-studio.png" alt="RTL- und LTR-Texte-Studio, das lokalisierte Schlüssel und fest codierte Strings vergleicht" width="100%"></a><br><b>Texte-Studio (RTL/LTR)</b><br>ARB, Slang, <code>easy_localization</code> (YAML/CSV) &amp; GetX-Schlüssel neben fest codierten UI-Texten, mit Schlüssel-Kopieraktionen &amp; Filtern.</td>
  </tr>
</table>

### Eingebettete technische Diagramme und präzise Gesundheitsregeln

<table>
  <tr>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=diagrams"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/diagrams.png" alt="Eingebettete technische Diagramme mit Navigationsgraph und einer Detailleiste" width="100%"></a><br><b>8 eingebettete technische Diagramme</b><br>Kontext, Layer, Matrix, Klassen, Hotspots, Navigation, Sequenz &amp; State &mdash; prüfen, ohne den Ablauf zu verlieren.</td>
    <td width="50%" valign="top"><a href="https://alisinaee.github.io/flutter_atlas/play.html?app=lichess&amp;tab=health"><img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/health.png" alt="Befundansicht mit 35 statischen Regeln, Schweregrad-Filtern und Beleglinks" width="100%"></a><br><b>35 Regeln zur Code-Gesundheit &amp; SARIF 2.1.0</b><br>Routen, Lebenszyklen, Deep Links, Secrets, <code>deny_imports</code>, Zyklen, Baselines, &amp; GitHub Code Scanning.</td>
  </tr>
</table>

Außerdem enthalten: **Routing** (Navigator, `go_router`, `auto_route`, GetX, Fluro, Beamer, Routemaster, Qlevar), **Workspaces** (`pub workspace:` / Melos), **eigene deklarative Berichtsansichten**, **Farbschemata Hell, Dunkel und System**, **`⌘K` Schnellsuche** sowie ein **Bericht in 11 Sprachen**, rechts nach links für Arabisch und Persisch.

## Wie flutter_atlas im Vergleich abschneidet

| Fähigkeit | flutter_atlas | `dart analyze` | Flutter DevTools | Manuelle Doku / Mermaid | KI, die Dateien durchsucht |
| --- | :---: | :---: | :---: | :---: | :---: |
| Screens der gesamten App, Navigation &amp; Ablaufkarte | ✓ | – | Nur zur Laufzeit | Schnell veraltet | Teilweise / Vermutungen |
| Swagger-API-Explorer &amp; OpenAPI-3.1-Export | ✓ | – | Nur Netzwerk | Manuell | Teilweise |
| Jede Tatsache durch `file:line`-Belege gestützt | ✓ | Diagnose | – | Manuell | Gefahr von Halluzinationen |
| Funktioniert offline ohne Build und ohne laufende App | ✓ | ✓ | Benötigt laufende App | ✓ | ✓ |
| Abdeckung je Kategorie &amp; nicht aufgelöste Lücken | ✓ | – | – | – | – |
| 15-Tool-MCP-Server (nur lesend) für KI-Agenten | ✓ | – | – | – | – |

## Befehle

| Befehl | Was er tut |
| --- | --- |
| `scan [path] [--out dir] [--json]` | Schreibt `.flutter_atlas/atlas.json` und `atlas.html` und gibt eine Zusammenfassung aus. `--languages en,fa` begrenzt die Sprachen. `--workspace` scannt jedes Flutter-Package eines Workspace. |
| `open [path] [--file lib/x.dart] [--out dir]` | Öffnet den Bericht, optional direkt an einer Datei. |
| `check [path] [--fail-on bug\|risk\|note]` | Exit 0 ohne Befunde, 1 Befunde, 2 Fehler. Außerdem `--json`, `--format github\|sarif`, `--baseline file`, `--write-baseline`. |
| `explain <file:line> [--json]` | Zeigt, was der Scanner aus den Aufrufen einer Zeile macht, und welchen Adapter man bei einem Fehlen konfigurieren muss. |
| `inspect <kind> [id] [--json]` | Gibt gespeicherte Karteneinträge aus: `screens`, `state`, `api`, `storage`, `models`, `overlays`, `packages`, `files`, `findings`, `gaps`. |
| `validate [--json]` | Prüft `flutter_atlas.yaml`, Überschreibungen und eigene Berichtsansichten. Exit 1 bei Problemen. |
| `render [--out dir]` | Rendert `atlas.html` aus der gespeicherten Karte neu, ohne erneut zu scannen. Außerdem `--languages`. |
| `export [--out file]` | Exportiert die HTTP-Aufrufe der App als OpenAPI-3.1-JSON (`--format openapi`). |
| `diff <old.json> [new.json] [--markdown]` | Zeigt, was sich zwischen zwei Scans geändert hat. Ohne `new.json` wird der aktuelle Ordner gescannt. |
| `serve [path] [--port n]` | Lokale Vorschau auf `127.0.0.1` (Standardport `4040`), die bei Änderungen an Code oder Konfiguration neu lädt. |
| `mcp [path]` | Nur lesender stdio-MCP-Server mit 15 Tools für KI-Coding-Agenten. |
| `init-ai [path] [--tool name] [--write]` | Erzeugt MCP-Konfiguration und Skill-Setup für KI-Coding-Tools. Gibt aus, außer `--write`. |

`explain` und `inspect` arbeiten auf dem aktuellen Ordner; für einen anderen `--project path` übergeben. `--verbose` zu jedem Befehl hinzufügen für vollständige Fehlerdetails.

## Konfiguration, Überschreibungen und CI

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/project-layer-ci.svg" alt="flutter_atlas-Konfiguration, nicht-destruktive Projektebene, Prüfung auf Beleg-Drift, Baseline-CI-Gate, SARIF 2.1.0, OpenAPI 3.1 und GitHub Action" width="840">
</p>

Eine optionale `flutter_atlas.yaml` im Projektstamm erlaubt, den Scanner an eigene Helfer anzupassen, Architekturgrenzen durchzusetzen und das Berichtslayout anzupassen:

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

`route_kind` ist `push`, `replace`, `reset` oder `modal`. `method_arg` kann stattdessen ein fester `method: POST` sein; `body_arg` und `query_arg` sind optional. `op` ist `read`, `write` oder `delete`. `from` und `to` nehmen einen Layer, `area:<name>`, `package:<name>` oder ein Pfadmuster.

Beide Dateien der Projektebene sind optional und können in Git committet werden. `atlas.json` ändert sich dadurch nie:

- `flutter_atlas/overrides.json` korrigiert oder ergänzt Fakten (jeweils mit Grund und geprüftem `file:line`) und unterdrückt Befunde, die falsch sind. Der Bericht kennzeichnet jede Überschreibung transparent.
- `flutter_atlas/views/<id>.json` fügt eigene deklarative Berichtsansichten hinzu (KPIs, Markdown, Tabellen, Endpunktlisten, Dateilisten, Ablaufgraphen, Karten), die unter der strikten offline CSP gerendert werden.

Formate und Beispiele stehen im [Skill](https://github.com/alisinaee/flutter_atlas/blob/main/ai/skills/flutter-atlas/SKILL.md). Nach dem Bearbeiten `flutter_atlas validate` ausführen.

### Berichtssprache

Der Bericht öffnet sich in der Sprache deines Browsers, wenn sie Englisch, Chinesisch (vereinfacht), Spanisch, Portugiesisch (Brasilien), Französisch, Deutsch, Russisch, Japanisch, Koreanisch, Arabisch oder Persisch ist. Ändern lässt sie sich unten in der Seitenleiste oder über einen Link mit `atlas.html?lang=fa`. Namen, Pfade, App-Texte und Befunde bleiben so, wie der Scan sie geschrieben hat. `--languages` ist eine andere Einstellung: Sie begrenzt, welche Übersetzungen deiner App der Bericht enthält.

### Nutzung in CI

`check --format sarif` schreibt SARIF 2.1.0 für Code Scanning (jeder Befund, der nicht in der Baseline steht; der Exit-Code richtet sich nach `--fail-on`). `export --format openapi [--out file]` schreibt die HTTP-Aufrufe der App als OpenAPI 3.1.

#### Baseline

`check --write-baseline` hält die heutigen Befunde in `flutter_atlas_baseline.json` fest. `check --baseline flutter_atlas_baseline.json` schlägt danach nur bei neuen Befunden fehl. Einträge passen nach Regel, Datei und Gegenstand (nie nach Zeilennummern), daher löst das Verschieben von Code keine falschen Fehler aus.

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

Befunde erscheinen als Annotationen. Mit `comment: 'true'` scannt die Action außerdem den Basis-Commit und pflegt einen einzigen PR-Diff-Kommentar (gibt nur eine Warnung aus, wenn ein Fork-Token keine Schreibrechte hat).

## Dart-API

`scanProject` gibt die Karte zurück, und `AtlasView` stellt typisierte, nur lesbare Listen für Architektur-Unit-Tests bereit. Siehe [example/example.dart](https://github.com/alisinaee/flutter_atlas/blob/main/example/example.dart).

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

## Abdeckung ist nicht Genauigkeit

Die Abdeckung wird pro Kategorie als **aufgelöst von insgesamt** gemeldet: wie viele Elemente das Tool gesehen und auch auflösen konnte. Es gibt keinen gemischten Gesamtprozentwert. Nicht aufgelöste Navigation wird ausdrücklich aufgelistet und nie stillschweigend verworfen.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/features/coverage.png" alt="Abdeckungsansicht mit Balken für aufgelöst von insgesamt je Kategorie und ausdrücklich aufgelisteten nicht aufgelösten Verknüpfungen mit Verweisen auf Datei:Zeile" width="760">
</p>

### Was abgedeckt ist

- Dart-Dateien unter `lib/` (ohne `*.g.dart`, `*.freezed.dart` und `lib/l10n`).
- `pubspec.yaml`, Übersetzungsdateien sowie Plattformeinstellungen für Android, iOS und macOS.
- Git-Commit, Remote-Adresse und jährliche Änderungszahlen, wenn man sich innerhalb eines Repositorys befindet.

Nicht abgedeckt: zur Laufzeit berechnete Routen und URLs, nativer Code, generierter Code und Packages außerhalb des gescannten Ordners. In einem Workspace erhält jedes Package eine eigene Karte ([doc/workspaces.md](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md)).

### Gemessene Genauigkeit

Gemessen an handgeschriebenen Antwortschlüsseln aus dem Quellcode („gefunden“ = Recall, „korrekt“ = Präzision):

| Kategorie | 3 Apps mit ungewöhnlichem Routing (gefunden) | (korrekt) | 9 Dev-Apps (gefunden) | (korrekt) |
| --- | :---: | :---: | :---: | :---: |
| Screens | 90% | 88% | 99% | 98% |
| Screen-Verknüpfungen | 50% | 90% | 98% | 97% |
| API-Aufrufe | 90% | 95% | 97% | 93% |
| State | 70% | 90% | 100% | 100% |
| Gespeicherte Daten | 81% | 94% | 98% | 89% |
| Dialoge und Meldungen | 83% | 73% | 89% | 99% |

Danach folgte ein zweiter Blindtest mit 5 weiteren Apps, die Screens auf eigene Weise öffnen (LocalSend, Namida, ServerBox, Open Food Facts, Thunder). Der Antwortschlüssel entstand vor dem ersten Scan aus einer Zufallsstichprobe von Stellen in jeder App. Er misst daher nur, was gefunden wird:

| Kategorie | Erster Scan (gefunden) | Nach Korrekturen (gefunden) |
| --- | :---: | :---: |
| Screen-Verknüpfungen | 44% (26 von 59) | 88% (52 von 59) |
| State | 76% (45 von 59) | 100% (59 von 59) |

Nach den Korrekturen wurden 60 zufällige Screen-Verknüpfungen von Hand geprüft: 58 waren richtig, 2 nennen den Lade-Screen, der vor dem eigentlichen Screen erscheint. In einer App sind 4 weitere falsche bekannt. Was fehlt, steht in [`benchmark/README.md`](https://github.com/alisinaee/flutter_atlas/blob/main/benchmark/README.md). Wenn deine App Screens auf eine Weise öffnet, die die Karte nicht erkennt, [sag uns Bescheid](https://github.com/alisinaee/flutter_atlas/issues/new?template=missed.yml).

Die 3 Apps waren bei der ersten Messung unbekannt (Screens 67% gefunden, Screen-Verknüpfungen 27% gefunden). Danach wurden Fehler behoben, daher sind sie kein Blindtest mehr. Gespeicherte Daten waren 93% korrekt, bevor HydratedBloc unterstützt wurde (12 neu gefundene HydratedBloc-Stellen in einer App fehlen im älteren Antwortschlüssel).

## Modell für Datenschutz und Belege

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/privacy-evidence-model.svg" alt="flutter_atlas-Vertrauensmodell mit Beleg-Vorrang: verpflichtende Datei:Zeile-Belege, ausdrückliche unres-Lücken, Abdeckung je Kategorie, Schutz vor unvertrauenswürdigen Eingaben, strikte offline CSP und Datenschutzgrenzen, die nur lokal gelten" width="840">
</p>

Scans und Berichte bleiben auf dem eigenen Rechner. Das Tool stellt keine Netzwerkanfragen und sendet keine Telemetrie. `serve` hört nur auf `127.0.0.1`.

Vor dem Teilen von `atlas.json` oder `atlas.html` ist zu beachten: Sie enthalten Bezeichner, Texte und Adressen aus dem Code, und `atlas.html` enthält außerdem den Projektpfad, wenn es mit `projectRoot` gerendert wird. Ein KI-Tool, das über `mcp` verbunden ist, sendet, was es liest, an den Anbieter dieses Tools.

## Passt gut zu LOGSPY

flutter_atlas liest Ihren Code. [LOGSPY](https://pub.dev/packages/logspy) zeigt die laufende App: Konsole, Fehler, Netzwerkaufrufe und Navigation. Beide haben einen MCP-Server. Ein Agent kann also eine fehlgeschlagene Anfrage in LOGSPY sehen und hier den Code nachschlagen, der sie sendet.

## Mehr erfahren

| Dokument | Was es abdeckt |
| --- | --- |
| [Regeln zur Code-Gesundheit](https://github.com/alisinaee/flutter_atlas/blob/main/doc/rules.md) | Alle 35 statischen Regeln, Schweregrade und wann jede Regel schweigt. |
| [KI &amp; MCP-Einrichtung](https://github.com/alisinaee/flutter_atlas/blob/main/doc/ai-setup.md) | Konfigurationsbeispiele für Claude, Codex, Antigravity, Cursor, Copilot, Gemini CLI &amp; OpenCode. |
| [Architektur](https://github.com/alisinaee/flutter_atlas/blob/main/doc/architecture.md) | Die Scan-Pipeline und was jedes Modul tut. |
| [Kartenschema](https://github.com/alisinaee/flutter_atlas/blob/main/doc/schema.md) | Vollständiges `atlas.json`-Format (Schema 1). |
| [Workspaces](https://github.com/alisinaee/flutter_atlas/blob/main/doc/workspaces.md) | Mehrere-Packages-`pub workspace:` und Melos-Unterstützung. |
| [Ziele &amp; Design](https://github.com/alisinaee/flutter_atlas/blob/main/doc/goals.md) | Fragen, die der Bericht beantwortet, und UI-Designregeln. |
| [Übersetzungen](https://github.com/alisinaee/flutter_atlas/blob/main/doc/translations.md) | Wie man eine Übersetzung korrigiert oder dem Bericht und der README eine Sprache hinzufügt. |
| [Roadmap](https://github.com/alisinaee/flutter_atlas/blob/main/doc/roadmap.md) | Was ausgeliefert ist und was als Nächstes geplant ist. |
| [Artikel: I gave an AI agent a map of the Lichess app. It didn't help.](https://dev.to/alisinaee/i-gave-an-ai-agent-a-map-of-the-lichess-app-it-didnt-help-948) | Was passierte, als ein Agent die Karte nutzte, und was der Scanner in Apps übersieht, die er nie gesehen hatte (auf Englisch). |
| [LinkedIn-Beitrag über flutter_atlas](https://www.linkedin.com/posts/alisinaee_flutter-dart-opensource-ugcPost-7544646723223302144-MbK5/) | Eine kurze Einführung mit Bildern, auf Persisch und Englisch. |
| [Changelog](https://github.com/alisinaee/flutter_atlas/blob/main/CHANGELOG.md) | Versionsverlauf. |

## Fragen und Ideen

Ein [Issue](https://github.com/alisinaee/flutter_atlas/issues) auf GitHub eröffnen. Wenn `flutter_atlas` beim Verstehen oder Aufräumen einer Flutter-Codebasis geholfen hat, hilft ein Like auf [pub.dev](https://pub.dev/packages/flutter_atlas) oder ein Stern auf [GitHub](https://github.com/alisinaee/flutter_atlas) anderen, es zu finden.

## Autor

Erstellt und gepflegt von **Ali Sinaee**, Senior Flutter Developer &amp; KI-Agenten-Engineering (`MCP`, Claude Code, Codex).

<p>
  <a href="https://alisinaee.github.io"><img src="https://img.shields.io/badge/Website-alisinaee.github.io-8B5CF6?style=flat" alt="Website"></a>
  <a href="https://github.com/alisinaee"><img src="https://img.shields.io/badge/GitHub-alisinaee-181717?style=flat&logo=github&logoColor=white" alt="GitHub"></a>
  <a href="https://www.linkedin.com/in/alisinaee/"><img src="https://img.shields.io/badge/LinkedIn-Ali_Sinaee-0A66C2?style=flat" alt="LinkedIn"></a>
</p>

## Lizenz

MIT © 2026 bis heute [Ali Sinaee](https://alisinaee.github.io). Siehe [LICENSE](https://github.com/alisinaee/flutter_atlas/blob/main/LICENSE).
