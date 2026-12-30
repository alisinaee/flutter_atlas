import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/bloc_event_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

List<Finding> _run(String source) => check(
  const BlocEventUnhandledRule(),
  project(files: {'lib/a.dart': source}),
);

const _events = '''
sealed class E {}
class Started extends E {}
class Stopped extends E {}
''';

String _bloc(
  String body, {
  String events = _events,
  String base = 'Bloc<E, int>',
}) =>
    '''
${events}class B extends $base {
  B() : super(0) {
    $body
  }
}
''';

void main() {
  test('reports an added event without a handler', () {
    final finding = _run(
      '${_bloc('on<Started>((e, emit) {});')}void f(B b) => b.add(Stopped());',
    ).single;
    expect(finding.title, 'B has no handler for Stopped');
    expect(finding.severity, Severity.bug);
    expect(places(finding), ['lib/a.dart:3', 'lib/a.dart:4', 'lib/a.dart:9']);
  });

  test('a sealed event that is never added is a note', () {
    final finding = _run(_bloc('on<Started>((e, emit) {});')).single;
    expect(finding.severity, Severity.note);
  });

  test('an unsealed event that is never added is not reported', () {
    final open = _events.replaceFirst('sealed', 'abstract');
    expect(_run(_bloc('on<Started>((e, emit) {});', events: open)), isEmpty);
  });

  test('parent handlers and parent blocs cover events', () {
    expect(_run(_bloc('on<E>((e, emit) {});')), isEmpty);
    expect(
      _run('''
${_events}class Base extends Bloc<E, int> {
  Base() : super(0) { on<Stopped>((e, emit) {}); }
}
class B extends Base {
  B() { on<Started>((e, emit) {}); }
}
'''),
      isEmpty,
    );
  });

  test('is silent when registrations cannot be read', () {
    const one = 'on<Started>((e, emit) {});';
    for (final source in [
      _bloc(''),
      _bloc('$one register(this);'),
      _bloc('$one onDebounced<Stopped>((e, emit) {});'),
      _bloc(one, base: 'ExternalBloc<E, int>'),
      _bloc(one, base: 'Bloc<E, int> with Extra'),
      _bloc('$one }\n  Stream<int> mapEventToState(E e) async* {'),
    ]) {
      expect(_run(source), isEmpty, reason: source);
    }
  });

  test('a project mixin without handlers does not hide a missing one', () {
    String source(String mixin) =>
        '$mixin\n${_bloc('on<Started>((e, emit) {});', base: 'Bloc<E, int> with M')}';
    expect(_run(source('mixin M { void log() {} }')), hasLength(1));
    expect(
      _run(source('mixin M on Bloc<E, int> { void h() { on<Stopped>(x); } }')),
      isEmpty,
    );
  });
}
