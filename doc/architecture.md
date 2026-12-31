# Architecture and package structure

> **More Flutter & Dart packages:** [alisinaee.github.io/packages](https://alisinaee.github.io/packages/) · [flutter_atlas README](../README.md) · [Live Demo](https://alisinaee.github.io/flutter_atlas/)

`flutter_atlas` parses each project once using the Dart `analyzer` AST, passes the extracted IR through a 5-stage pure-Dart static pipeline, and emits local-only artifacts with zero builds, zero `pub get`, and zero network calls.

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/architecture.svg" alt="flutter_atlas end-to-end static analysis pipeline: read-only inputs feed a 5-stage pure-Dart pipeline producing offline HTML studio, CI/SARIF/OpenAPI outputs, 15-tool MCP server, and Dart library API" width="840">
</p>

The repository separates AST extraction, semantic mapping, health checks, project overlays, web UI bundling, and MCP serving into small, focused Dart modules:

<p align="center">
  <img src="https://raw.githubusercontent.com/alisinaee/flutter_atlas/main/doc/assets/package-structure.svg" alt="flutter_atlas package structure showing bin/flutter_atlas.dart, lib/flutter_atlas.dart, ai plugin, action.yml, core lib/src modules, and verification/delivery modules" width="840">
</p>

| Module / Path | Role |
| --- | --- |
| `bin/flutter_atlas.dart` → `lib/src/cli/` | 12 CLI commands (`scan`, `open`, `check`, `explain`, `inspect`, `validate`, `render`, `export`, `diff`, `serve`, `mcp`, `init-ai`). |
| `lib/flutter_atlas.dart` | Public Dart API exporting `scanProject`, `Atlas`, `AtlasView`, `diffAtlases`, `renderHtml`, and `AtlasConfig`. |
| `lib/src/scan/` & `lib/src/ir/` | Project/workspace discovery, `ParsedSources` AST cache, git metadata, config loader, and per-file IR extraction. |
| `lib/src/types/` & `lib/src/map/` | Static type/call resolver, screens, routes, hubs, triggers, HTTP/WS/Firestore/Supabase APIs, DTOs, storage, coverage & adapters. |
| `lib/src/code/` & `lib/src/texts/` | Feature areas, 5 layers, Tarjan SCC import cycles, workspace cross-member edges, and ARB/Slang/`easy_localization`/GetX catalog. |
| `lib/src/health/` & `lib/src/project/` | 35 precision health rules, architecture limits (`deny_imports`), non-destructive overrides, custom views & evidence drift checks. |
| `lib/src/diff/` & `lib/src/export/` | Map diffing, line-independent CI baselines, finding IDs, OpenAPI 3.1 JSON, and SARIF 2.1.0 exporters. |
| `lib/src/report/` & `web/` | Offline CSS/JS report studio bundled into `assets.g.dart` and rendered as a single self-contained `atlas.html`. |
| `lib/src/mcp/` & `lib/src/serve/` | 15-tool stdio MCP server, SHA-256 staleness detection, local `notes.json`, and localhost-only live-reload server (`127.0.0.1:4040`). |
| `ai/` & `action.yml` | Bundled AI plugin manifest, `SKILL.md` guide, and GitHub Action for PR annotations, SARIF, and diff comments. |
