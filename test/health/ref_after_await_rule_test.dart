import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/ui_ref_after_await_rule.dart';
import 'package:test/test.dart';

import 'fixture.dart';

List<Finding> _run(String source) => check(
  const RiverpodRefAfterDisposeRule(),
  project(files: {'lib/a.dart': source}),
);

String _state(String body) =>
    '''
class _S extends ConsumerState<W> {
  Future<void> save() async {
    $body
  }
}
''';

void main() {
  test('reports ref used after an await in a ConsumerState', () {
    final finding = _run(_state('await f();\n    ref.read(p);')).single;
    expect(finding.title, '_S.save uses ref after an await');
    expect(finding.severity, Severity.risk);
    expect(places(finding), ['lib/a.dart:3', 'lib/a.dart:4']);
  });

  test('is silent with a guard, before the await, or without member use', () {
    for (final body in [
      'ref.read(p); await f();',
      'await f(); if (!mounted) return; ref.read(p);',
      'await f(); if (!context.mounted) return; ref.read(p);',
      'await f(); if (ref.mounted) { ref.read(p); }',
      'await f(); helper(ref);',
    ]) {
      expect(_run(_state(body)), isEmpty, reason: body);
    }
  });

  test('does not repeat what context-after-await reports', () {
    expect(_run(_state('await f();\n    ref.read(p).show(context);')), isEmpty);
  });

  test('is silent for the ref of a nested Consumer', () {
    expect(
      _run(
        _state(
          'build((context, ref) { go(() async { await f(); ref.read(p); }); });',
        ),
      ),
      isEmpty,
    );
  });

  test('reports auto-dispose notifiers as a note', () {
    const method = '  Future<void> go() async { await f(); ref.read(p); }\n';
    for (final source in [
      '@riverpod\nclass N extends _\$N {\n$method}',
      'class N extends AutoDisposeNotifier<int> {\n$method}',
      'class N extends Notifier<int> {\n$method}\n'
          'final p = NotifierProvider.autoDispose<N, int>(N.new);',
    ]) {
      expect(_run(source).single.severity, Severity.note, reason: source);
    }
  });

  test('is silent for notifiers that are kept alive or guarded', () {
    const method = '  Future<void> go() async { await f(); ref.read(p); }\n';
    for (final source in [
      '@Riverpod(keepAlive: true)\nclass N extends _\$N {\n$method}',
      'class N extends Notifier<int> {\n$method}',
      '@riverpod\nclass N extends _\$N {\n  void h() => ref.keepAlive();\n$method}',
      '@riverpod\nclass N extends _\$N {\n'
          '  Future<void> go() async { await f(); if (!ref.mounted) return; ref.read(p); }\n}',
      '@riverpod\nclass N extends _\$N {\n'
          '  Future<int> build() async { await f(); return ref.watch(p); }\n}',
    ]) {
      expect(_run(source), isEmpty, reason: source);
    }
  });

  test('is silent behind an own disposal flag or for helpers of build', () {
    for (final body in [
      '  Object? _key = 1;\n'
          '  int build() { ref.onDispose(() { _key = null; }); return 0; }\n'
          '  Future<void> go() async { final k = _key; await f(); '
          'if (k == _key) { ref.read(p); } }\n',
      '  Future<int> build() async => _load();\n'
          '  Future<int> _load() async { await f(); return ref.watch(p); }\n',
    ]) {
      expect(_run('@riverpod\nclass N extends _\$N {\n$body}'), isEmpty);
    }
  });
}
