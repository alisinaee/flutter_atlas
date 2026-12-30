import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/subscription_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

const _rule = StreamSubscriptionNotCancelledRule();

List<Finding> _run(String source, [Map<String, String> more = const {}]) =>
    check(_rule, project(files: {'lib/a.dart': source, ...more}));

String _state(String members) =>
    '''
class _PageState extends State<Page> {
  StreamSubscription<int>? _sub;

  void initState() {
    _sub = ticks.listen((_) {});
  }
$members
}
''';

void main() {
  test('reports a subscription that is never cancelled', () {
    final finding = _run(_state('')).single;
    expect(finding.title, '_PageState never cancels _sub');
    expect(places(finding), ['lib/a.dart:2', 'lib/a.dart:5']);
  });

  test('reports a Cubit and a class with its own close()', () {
    const body = '''
  late final StreamSubscription<int> _sub = ticks.listen((_) {});
''';
    expect(_run('class A extends Cubit<int> {\n$body}'), hasLength(1));
    expect(_run('class B {\n$body  void close() {}\n}'), hasLength(1));
  });

  test('is silent without a lifecycle', () {
    expect(
      _run(
        'class A {\n  StreamSubscription? _s;\n  void go() { _s = t.listen((_) {}); }\n}',
      ),
      isEmpty,
    );
  });

  test('is silent when cancelled or handed on', () {
    for (final member in [
      'void dispose() { _sub?.cancel(); }',
      'void dispose() { _stop(); }\n  void _stop() => _sub!.cancel();',
      'void dispose() { cancelAll([_sub]); }',
      'void dispose() { _bag.add(_sub!); }',
      'void dispose() { final s = _sub; s?.cancel(); }',
      'void dispose() { this._sub?.cancel(); }',
    ]) {
      expect(_run(_state(member)), isEmpty, reason: member);
    }
  });

  test('is silent when a part or a mixin releases it', () {
    expect(
      _run("part 'b.dart';\n${_state('')}", {
        'lib/b.dart':
            "part of 'a.dart';\nvoid f(_PageState s) => s._sub?.cancel();",
      }),
      isEmpty,
    );
    final mixed = _state('').replaceFirst('<Page> {', '<Page> with Releases {');
    expect(
      check(
        _rule,
        project(
          files: {
            'lib/a.dart': mixed,
            'lib/m.dart': 'mixin Releases { void f() { _sub; } }',
          },
          ir: [
            {
              'f': 'lib/m.dart',
              'classes': [
                {'n': 'Releases'},
              ],
            },
          ],
        ),
      ),
      isEmpty,
    );
  });

  test('is silent for lists and for streams that end by themselves', () {
    expect(
      _run('''
class A extends Cubit<int> {
  final List<StreamSubscription> _subs = [];
  void go() { _subs.add(t.listen((_) {})); }
}
'''),
      isEmpty,
    );
    expect(_run(_state('').replaceFirst('ticks.', 'ticks.take(1).')), isEmpty);
    final own = _state(
      '  final _c = StreamController<int>();\n  void dispose() { _c.close(); }',
    ).replaceFirst('ticks.', '_c.stream.');
    expect(_run(own), isEmpty);
  });
}
