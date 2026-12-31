# AI Tool Setup for `flutter_atlas`

> **More Flutter & Dart packages:** [alisinaee.github.io/packages](https://alisinaee.github.io/packages/) · [flutter_atlas README](../README.md) · [Live Demo](https://alisinaee.github.io/flutter_atlas/)

Install the tool, then run one command in your Flutter project. This one is for Claude Code:

```bash
dart pub global activate flutter_atlas
flutter_atlas init-ai --tool claude --write
```

You do not need to scan first. The server scans the project the first time your AI tool asks something, and saves the map in `.flutter_atlas/`. If your tool cannot find `flutter_atlas`, add Dart's global package folder (`~/.pub-cache/bin`, or `%LOCALAPPDATA%\Pub\Cache\bin` on Windows) to your `PATH`. If the server stops starting after a Dart upgrade, run the first command again.

`flutter_atlas init-ai` prints these settings. `flutter_atlas init-ai --write --tool <name>` creates or extends the project file (`claude`, `codex`, `antigravity`, `cursor`, `vscode`, `opencode`, `gemini`) and never replaces an existing file or key. Settings in your home folder are not written.

## Tools

The server has 15 tools. All only read the project, except `rescan` (writes `.flutter_atlas/atlas.json`) and `add_note` (writes `.flutter_atlas/notes.json`). None writes `flutter_atlas.yaml` or `flutter_atlas/`: the agent edits those files itself.

- Query the map: `overview`, `list_items`, `get_item`, `search_map`, `find_by_file`, `trace_links`, `navigation_graph`, `impact_of_file`, `list_gaps`, `get_evidence`.
- Improve the map: `explain_line` says why a call on a line was or was not recognised; `validate_project_layer` lists what is wrong in the configuration, overrides and views.
- Maintain: `rescan`, `add_note`, `list_notes`.

Answers include the project layer (overrides are labelled, suppressed findings are left out) and pick up edits to it on the next call. The scanned map itself, and with it the effect of `flutter_atlas.yaml` on screens, calls and findings, changes only after `rescan` (or a restart after `flutter_atlas scan`).

## Claude Code (Verified)

Install the plugin in `ai/` (server and skill), through the marketplace file at the repository root:

```bash
claude plugin marketplace add <path or git URL of this repository>
claude plugin install flutter-atlas@flutter-atlas-marketplace
```

Or add a project-level `.mcp.json`:

```json
{
  "mcpServers": {
    "flutter-atlas": {
      "command": "flutter_atlas",
      "args": ["mcp"]
    }
  }
}
```

Or add via CLI:

```bash
claude mcp add flutter-atlas -- flutter_atlas mcp
```

## Codex CLI (Verified)

Add via CLI or edit `~/.codex/config.toml` (or `.codex/config.toml` in the project):

```bash
codex mcp add flutter-atlas -- flutter_atlas mcp
```

```toml
[mcp_servers.flutter-atlas]
command = "flutter_atlas"
args = ["mcp"]
```

## Antigravity (Verified)

Add to `~/.gemini/config/mcp_config.json` (or open **Manage MCP Servers -> View raw config**):

```json
{
  "mcpServers": {
    "flutter-atlas": {
      "command": "flutter_atlas",
      "args": ["mcp"]
    }
  }
}
```

## Cursor (Verified)

Add to `.cursor/mcp.json` (project) or `~/.cursor/mcp.json` (global):

```json
{
  "mcpServers": {
    "flutter-atlas": {
      "type": "stdio",
      "command": "flutter_atlas",
      "args": ["mcp"]
    }
  }
}
```

## Copilot / VS Code (Verified; two formats depending on mode)

VS Code workspace `.vscode/mcp.json` uses top-level `"servers"`:

```json
{
  "servers": {
    "flutter-atlas": {
      "type": "stdio",
      "command": "flutter_atlas",
      "args": ["mcp"]
    }
  }
}
```

GitHub Copilot agent workspace `.mcp.json` (or `~/.copilot/mcp-config.json`) uses top-level `"mcpServers"`:

```json
{
  "mcpServers": {
    "flutter-atlas": {
      "type": "stdio",
      "command": "flutter_atlas",
      "args": ["mcp"]
    }
  }
}
```

## Gemini CLI (Verified)

Add to `~/.gemini/settings.json` or `.gemini/settings.json`:

```json
{
  "mcpServers": {
    "flutter-atlas": {
      "command": "flutter_atlas",
      "args": ["mcp"]
    }
  }
}
```

## OpenCode (Verified; schema varies slightly by minor version)

Add to `opencode.json` (project) or `~/.config/opencode/opencode.jsonc` (global). Current `mcp.servers` layout:

```json
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "servers": {
      "flutter-atlas": {
        "type": "local",
        "command": ["flutter_atlas", "mcp"],
        "disabled": false
      }
    }
  }
}
```

*(Note: some OpenCode versions place server keys directly under `"mcp"` with `"enabled": true` instead of `"mcp.servers"` — verify against your installed `opencode` schema if needed.)*
