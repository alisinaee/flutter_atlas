import 'dart:io';

/// Embeds `web/index.html`, `web/app.css`, and `web/app.js` into
/// `lib/src/report/assets.g.dart`.
///
/// Pass `--check` to exit non-zero when the generated file is out of date.
void main(List<String> args) {
  final checkOnly = args.contains('--check');
  final expected = generateAssetsDart(
    html: File('web/index.html').readAsStringSync(),
    css: File('web/app.css').readAsStringSync(),
    js: File('web/app.js').readAsStringSync(),
  );
  final outFile = File('lib/src/report/assets.g.dart');

  if (checkOnly) {
    if (!outFile.existsSync()) {
      stderr.writeln('Missing ${outFile.path}. Run: dart run tool/embed_assets.dart');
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

/// Builds the Dart source for `lib/src/report/assets.g.dart`.
String generateAssetsDart({
  required String html,
  required String css,
  required String js,
}) {
  final buf = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT EDIT BY HAND.')
    ..writeln('// Run: dart run tool/embed_assets.dart')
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
