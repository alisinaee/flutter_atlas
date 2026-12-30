import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/cli/cli_context.dart';
import 'package:flutter_atlas/src/cli/cli_runner.dart';
import 'package:flutter_atlas/src/map/explain.dart';
import 'package:flutter_atlas/src/scan/atlas_config.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const String _root = 'test/fixtures/custom_patterns';

List<CallExplanation> _explain(
  String file,
  int line, {
  bool configured = false,
}) => explainLine(
  projectRoot: _root,
  file: file,
  line: line,
  adapters: configured
      ? AtlasConfig.load(_root).adapters
      : const ProjectAdapters(),
).calls;

Matcher _fails(String text) => throwsA(
  isA<ExplainException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  const home = 'lib/screens/home_screen.dart';
  const gateways = 'lib/data/gateways.dart';

  test('suggests the Type.member of a missed call', () {
    final call = _explain(home, 23).first;
    expect(call.category, isNull);
    expect(call.suggestion, 'AppNav.open');
    expect(_explain(gateways, 16).single.suggestion, 'GatewayClient.send');
    expect(
      _explain('lib/data/session_store.dart', 13).single.suggestion,
      'AppKv.delete',
    );
  });

  test('names a top-level function and an inherited method as configured', () {
    expect(_explain(home, 31).first.suggestion, 'openModal');
    expect(_explain(gateways, 33).single.suggestion, 'GatewayClient.send');
  });

  test('says which adapter claimed a call', () {
    final call = _explain(home, 23, configured: true).first;
    expect(call.category, 'navigation');
    expect(call.adapter, 'AppNav.open');
    expect(call.suggestion, isNull);
    expect(
      _explain(gateways, 16, configured: true).single.toJson(),
      containsPair('category', 'api'),
    );
  });

  test('says why an unreadable destination is unresolved', () {
    final call = _explain(
      'lib/screens/checkout_screen.dart',
      12,
      configured: true,
    ).single;
    expect(call.category, 'navigation');
    expect(call.reason, contains('unres'));
  });

  test('shows the project declaration and state-holder calls', () {
    final call = _explain(home, 47, configured: true).first;
    expect(call.receiverType, 'CartController');
    expect(call.declaration, (file: 'lib/state/cart_controller.dart', line: 8));
    expect(call.category, 'state');
  });

  test('refuses paths and lines outside the project', () {
    expect(
      () => _explain('../custom_patterns/lib/main.dart', 1),
      _fails('inside'),
    );
    expect(() => _explain('/etc/hosts', 1), _fails('inside'));
    expect(() => _explain('lib/nope.dart', 1), _fails('no file'));
    expect(() => _explain('pubspec.yaml', 1), _fails('lib/'));
    expect(() => _explain('lib/main.dart', 0), _fails('lines 1 to'));
    expect(() => _explain('lib/main.dart', 999), _fails('lines 1 to'));
  });

  test('refuses a link that leaves the project', () {
    final temp = Directory.systemTemp.createTempSync('atlas_explain_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final project = Directory(p.join(temp.path, 'app', 'lib'))
      ..createSync(recursive: true);
    final outside = File(p.join(temp.path, 'secret.dart'))
      ..writeAsStringSync('void main() => print(1);\n');
    Link(p.join(project.path, 'out.dart')).createSync(outside.path);
    expect(
      () => explainLine(
        projectRoot: p.join(temp.path, 'app'),
        file: 'lib/out.dart',
        line: 1,
      ),
      _fails('leaves the project'),
    );
  }, testOn: '!windows');

  test('the command prints JSON and exits 0, or 2 for a bad place', () async {
    final out = StringBuffer();
    final err = StringBuffer();
    final context = CliContext(out: out, err: err);
    expect(
      await runCli([
        'explain',
        '$home:23',
        '--json',
        '--project',
        _root,
      ], context: context),
      0,
    );
    final json = jsonDecode('$out') as Map<String, Object?>;
    expect(json['line'], 23);
    expect(
      (json['calls']! as List).first,
      containsPair('adapter', 'AppNav.open'),
    );
    expect(
      await runCli(['explain', home, '--project', _root], context: context),
      2,
    );
    expect(
      await runCli([
        'explain',
        'lib/nope.dart:1',
        '--project',
        _root,
      ], context: context),
      2,
    );
  });
}
