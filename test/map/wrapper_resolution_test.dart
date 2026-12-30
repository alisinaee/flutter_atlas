import 'package:test/test.dart';

import 'map_fixture.dart';

/// Wrapper methods named like common SDK methods must only be matched through
/// the receiver's type, never by name.
const _names = [
  'join', 'get', 'add', 'delete', 'put', 'send', 'read', 'write', 'remove', //
  'open',
];

void main() {
  final wrappers = [
    for (final n in _names)
      "  Future<void> $n(String id) => dio.post('/rooms/\$id/$n');",
  ].join('\n');
  final unrelated = [
    for (final n in _names) '    thing.$n("x");\n    mystery().$n("y");',
  ].join('\n');

  test('a call on another receiver is not the wrapper', () {
    final map = mapOfProject({
      'lib/repo.dart':
          '''
import 'package:dio/dio.dart';

class RoomRepository {
  RoomRepository(this.dio);
  final Dio dio;
$wrappers
}
''',
      'lib/main.dart':
          '''
import 'repo.dart';

void main() {
  final list = <String>[];
  list.join(', ');
  list..add('a')..remove('a');
}

void other(dynamic thing) {
$unrelated
}

void real(RoomRepository repo) {
  repo.join('lobby');
}
''',
    });

    final calls = [for (final c in listOf(map, 'api')) '${c['u']} ${c['f']}'];
    expect(calls, contains('/rooms/lobby/join lib/main.dart'));
    expect(calls.where((c) => c.endsWith('lib/main.dart')), hasLength(1));
  });
}
