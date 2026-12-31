import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'skill_text.dart';

const String _serverName = 'flutter-atlas';

const Map<String, Object> _stdioServer = {
  'command': 'flutter_atlas',
  'args': ['mcp'],
};

/// The project file where a tool looks for MCP servers.
sealed class McpConfig {
  const McpConfig();
}

/// A JSON file with the server under [keys].
class JsonConfig extends McpConfig {
  const JsonConfig(this.path, this.keys, this.server, {this.extra = const {}});

  final String path;
  final List<String> keys;
  final Map<String, Object> server;

  /// Top-level entries added only when the file is new.
  final Map<String, Object> extra;

  String get snippet {
    Object nested = {_serverName: server};
    for (final key in keys.reversed) {
      nested = {key: nested};
    }
    return _encode({...extra, ...nested as Map<String, Object>});
  }
}

/// Codex's TOML file; a new table is appended at the end.
class TomlConfig extends McpConfig {
  const TomlConfig(this.path);

  final String path;

  String get snippet =>
      '[mcp_servers.$_serverName]\ncommand = "flutter_atlas"\nargs = ["mcp"]\n';
}

/// A tool whose MCP settings live in the user's home, which we do not edit.
class UserConfig extends McpConfig {
  const UserConfig(this.path, this.snippet);

  final String path;
  final String snippet;
}

/// How one AI tool is set up.
class AiTool {
  const AiTool(this.config, {this.skillPath, this.command});

  final McpConfig config;

  /// Where the tool reads project skills, if it does.
  final String? skillPath;

  /// A command that does the same as editing the file.
  final String? command;
}

const String _skillFile = 'skills/$_serverName/SKILL.md';

/// The supported tools, by `--tool` value.
final Map<String, AiTool> aiTools = {
  'claude': const AiTool(
    JsonConfig('.mcp.json', ['mcpServers'], _stdioServer),
    skillPath: '.claude/$_skillFile',
    command: 'claude mcp add $_serverName -- flutter_atlas mcp',
  ),
  'codex': const AiTool(
    TomlConfig('.codex/config.toml'),
    skillPath: '.agents/$_skillFile',
    command: 'codex mcp add $_serverName -- flutter_atlas mcp',
  ),
  'antigravity': AiTool(
    UserConfig(
      '~/.gemini/config/mcp_config.json',
      const JsonConfig('', ['mcpServers'], _stdioServer).snippet,
    ),
    skillPath: '.agents/$_skillFile',
  ),
  'cursor': const AiTool(
    JsonConfig(
      '.cursor/mcp.json',
      ['mcpServers'],
      {'type': 'stdio', ..._stdioServer},
    ),
  ),
  'vscode': const AiTool(
    JsonConfig(
      '.vscode/mcp.json',
      ['servers'],
      {'type': 'stdio', ..._stdioServer},
    ),
  ),
  'opencode': const AiTool(
    JsonConfig(
      'opencode.json',
      ['mcp', 'servers'],
      {
        'type': 'local',
        'command': ['flutter_atlas', 'mcp'],
        'disabled': false,
      },
      extra: {r'$schema': 'https://opencode.ai/config.json'},
    ),
  ),
  'gemini': const AiTool(
    JsonConfig('.gemini/settings.json', ['mcpServers'], _stdioServer),
  ),
};

/// The instructions printed for [tool].
String describeSetup(String name, AiTool tool) {
  final (path, snippet) = switch (tool.config) {
    JsonConfig config => (config.path, config.snippet),
    TomlConfig config => (config.path, config.snippet),
    UserConfig config => (config.path, config.snippet),
  };
  final out = StringBuffer()
    ..writeln('## $name')
    ..writeln('Add to $path:')
    ..writeln(snippet.trimRight());
  if (tool.command != null) out.writeln('Or run: ${tool.command}');
  if (tool.skillPath != null) out.writeln('Skill file: ${tool.skillPath}');
  return out.toString();
}

/// Whether a project file under [root] already names the MCP server.
///
/// Settings in the user's home folder are not read, so they do not count.
bool hasAiSetup(String root) => aiTools.values.any((tool) {
  final path = switch (tool.config) {
    JsonConfig(:final path) || TomlConfig(:final path) => path,
    UserConfig() => null,
  };
  if (path == null) return false;
  final file = _projectFile(root, path);
  if (file == null || !file.existsSync()) return false;
  try {
    return String.fromCharCodes(file.readAsBytesSync()).contains(_serverName);
  } on FileSystemException {
    return false;
  }
});

/// Writes the project files of [tool] under [root] and reports each step.
/// Existing files and keys are never overwritten.
List<String> writeSetup(String root, AiTool tool) => [
  switch (tool.config) {
    JsonConfig config => _writeJson(root, config),
    TomlConfig config => _writeToml(root, config),
    UserConfig(:final path, :final snippet) =>
      'Not written: $path is outside the project. Add this yourself:\n'
          '${snippet.trimRight()}',
  },
  if (tool.skillPath case final path?) _writeSkill(root, path),
];

String _writeJson(String root, JsonConfig config) {
  final path = config.path;
  final file = _projectFile(root, path);
  if (file == null) return _linked(path);
  if (!file.existsSync()) {
    _write(file, '${config.snippet}\n');
    return 'Created $path';
  }

  final manual =
      'Left $path unchanged because it could not be merged safely. '
      'Add this yourself:\n${config.snippet}';
  final Object? document;
  try {
    document = jsonDecode(file.readAsStringSync());
  } on Object {
    return manual;
  }
  if (document is! Map<String, Object?>) return manual;
  var node = document;
  for (final key in config.keys) {
    final child = node.putIfAbsent(key, () => <String, Object?>{});
    if (child is! Map<String, Object?>) return manual;
    node = child;
  }
  if (node.containsKey(_serverName)) {
    return 'Left $path unchanged: it already has "$_serverName".';
  }
  node[_serverName] = config.server;
  _write(file, '${_encode(document)}\n');
  return 'Added "$_serverName" to $path';
}

String _writeToml(String root, TomlConfig config) {
  final path = config.path;
  final file = _projectFile(root, path);
  if (file == null) return _linked(path);
  final current = file.existsSync() ? file.readAsStringSync() : '';
  if (RegExp('mcp_servers\\s*\\.\\s*["\']?$_serverName').hasMatch(current)) {
    return 'Left $path unchanged: it already has "$_serverName".';
  }
  // An inline "mcp_servers = {...}" cannot be extended by a new table.
  if (RegExp(r'^\s*mcp_servers\s*=', multiLine: true).hasMatch(current)) {
    return 'Left $path unchanged. Add this server to it yourself:\n'
        '${config.snippet}';
  }
  final separator = current.isEmpty
      ? ''
      : current.endsWith('\n')
      ? '\n'
      : '\n\n';
  _write(file, '$current$separator${config.snippet}');
  return current.isEmpty ? 'Created $path' : 'Added "$_serverName" to $path';
}

String _writeSkill(String root, String path) {
  final file = _projectFile(root, path);
  if (file == null) return _linked(path);
  if (file.existsSync()) return 'Left $path unchanged: it already exists.';
  _write(file, skillText);
  return 'Created $path';
}

/// The file at [relative], or null when a link leads through it: a scanned
/// project must not be able to redirect the write elsewhere.
File? _projectFile(String root, String relative) {
  var path = root;
  for (final part in p.posix.split(relative)) {
    path = p.join(path, part);
    if (FileSystemEntity.isLinkSync(path)) return null;
  }
  return File(path);
}

String _linked(String path) =>
    'Left $path unchanged: it goes through a symbolic link.';

void _write(File file, String text) {
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(text);
}

String _encode(Object value) =>
    const JsonEncoder.withIndent('  ').convert(value);
