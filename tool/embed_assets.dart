import 'dart:convert';
import 'dart:io';

import 'ui_messages.dart';

/// Embeds `web/index.html`, `web/css/*.css`, `web/js/*.js`, and the
/// translations in `web/i18n/*.json` into `lib/src/report/assets.g.dart`.
///
/// Pass `--check` to exit non-zero when the generated file is out of date.
const List<String> _cssFiles = [
  'web/css/tokens.css',
  'web/css/shell.css',
  'web/css/components.css',
  'web/css/canvas.css',
  'web/css/views.css',
];

const List<String> _jsFiles = [
  'web/js/00-i18n.js',
  'web/js/01-core.js',
  'web/js/02-ui-kit.js',
  'web/js/03-shell.js',
  'web/js/04-dashboard.js',
  'web/js/05-graph-engine.js',
  'web/js/06-map-views.js',
  'web/js/07-texts-view.js',
  'web/js/08-data-views.js',
  'web/js/09-code-quality-views.js',
  'web/js/09-custom-views.js',
  'web/js/10-router.js',
];

void main(List<String> args) {
  final checkOnly = args.contains('--check');
  final css = _cssFiles
      .map((path) => File(path).readAsStringSync())
      .join('\n\n');
  final jsBody = _jsFiles
      .map((path) => File(path).readAsStringSync())
      .join('\n\n');
  final js =
      "(function () {\n  'use strict';\n\n${_uiCatalogsScript()}\n$jsBody\n}());\n";

  final expected = generateAssetsDart(
    html: File('web/index.html').readAsStringSync(),
    css: css,
    js: js,
  );
  final outFile = File('lib/src/report/assets.g.dart');

  if (checkOnly) {
    if (!outFile.existsSync()) {
      stderr.writeln(
        'Missing ${outFile.path}. Run: dart run tool/embed_assets.dart',
      );
      exitCode = 1;
      return;
    }
    final actual = outFile.readAsStringSync();
    if (actual != expected) {
      stderr.writeln(
        '${outFile.path} is out of date. Run: dart run tool/embed_assets.dart',
      );
      exitCode = 1;
      return;
    }
    stdout.writeln('${outFile.path} is up to date.');
    return;
  }

  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(expected);
  stdout.writeln('Wrote ${outFile.path}.');
}

/// Declares `UI_KEYS` and `UI_CATALOGS`: each language lists its texts in the
/// order of the keys, so that the keys are written once.
String _uiCatalogsScript() {
  final keys = readUiMessages().keys;
  final buf = StringBuffer()
    ..writeln('  const UI_KEYS = ${_scriptJson(keys)};')
    ..writeln('  const UI_CATALOGS = {');
  for (final MapEntry(key: language, value: catalog)
      in readCatalogs().entries) {
    final texts = [for (final key in keys) catalog[key]];
    buf.writeln('    ${_scriptJson(language)}: ${_scriptJson(texts)},');
  }
  return (buf..writeln('  };')).toString();
}

String _scriptJson(Object value) =>
    jsonEncode(value).replaceAll('<', r'\u003c');

/// Builds the Dart source for `lib/src/report/assets.g.dart`.
String generateAssetsDart({
  required String html,
  required String css,
  required String js,
}) {
  final buf = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT EDIT BY HAND.')
    ..writeln('// Run: dart run tool/embed_assets.dart')
    ..writeln('// dart format off')
    ..writeln()
    ..writeln('/// Template HTML for the self-contained project map report.')
    ..writeln('const String reportHtmlTemplate =')
    ..write(_dartStringLiteral(html))
    ..writeln(';')
    ..writeln()
    ..writeln('/// Stylesheet embedded in the project map report.')
    ..writeln('const String reportCss =')
    ..write(_dartStringLiteral(css))
    ..writeln(';')
    ..writeln()
    ..writeln('/// JavaScript application embedded in the project map report.')
    ..writeln('const String reportJs =')
    ..write(_dartStringLiteral(js))
    ..writeln(';');
  return buf.toString();
}

String _dartStringLiteral(String value) {
  final normalized = value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final lines = normalized.split('\n');
  final buf = StringBuffer();
  for (var i = 0; i < lines.length; i++) {
    final suffix = i < lines.length - 1 ? r'\n' : '';
    buf.writeln("    '${_escapeDartLine(lines[i])}$suffix'");
  }
  return buf.toString();
}

String _escapeDartLine(String line) {
  final buf = StringBuffer();
  for (final codeUnit in line.codeUnits) {
    switch (codeUnit) {
      case 0x5c: // \
        buf.write(r'\\');
      case 0x27: // '
        buf.write(r"\'");
      case 0x24: // $
        buf.write(r'\$');
      case 0x09: // \t
        buf.write(r'\t');
      case 0x2028: // U+2028
        buf.write(r'\u2028');
      case 0x2029: // U+2029
        buf.write(r'\u2029');
      default:
        if (codeUnit < 0x20) {
          buf.write(r'\u');
          buf.write(codeUnit.toRadixString(16).padLeft(4, '0'));
        } else {
          buf.writeCharCode(codeUnit);
        }
    }
  }
  return buf.toString();
}
