# AI Tool Setup for `flutter_atlas`

Prerequisites: ensure `flutter_atlas` is on your `PATH`, and scan your Flutter project once so `.flutter_atlas/atlas.json` exists:

```bash
flutter_atlas scan
```

`flutter_atlas init-ai` prints these settings. `flutter_atlas init-ai --write --tool <name>` creates or extends the project file (`claude`, `codex`, `antigravity`, `cursor`, `vscode`, `opencode`, `gemini`) and never replaces an existing file or key. Settings in your home folder are not written.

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
