import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/export/openapi_exporter.dart';
import 'package:test/test.dart';

import 'fixture_dir.dart';
import 'map_fixture.dart';

List<String> _requests(Map<String, Object?> map) => [
  for (final call in listOf(map, 'api'))
    '${at(call)} ${call['v']} ${call['u']}',
]..sort();

void main() {
  test('lists every Firestore request with its path, and nothing else', () {
    final map = mapOfFixture('cloud_firestore');
    const repo = 'user_repository.dart';
    expect(
      _requests(map),
      [
        '$repo:17 ADD firestore:/users',
        '$repo:20 GET firestore:/users/{id}',
        '$repo:26 LISTEN firestore:/users/{id}/posts',
        '$repo:29 SET firestore:/users/{id}',
        '$repo:33 UPDATE firestore:/users/{id}',
        '$repo:34 SET firestore:/config/audit',
        '$repo:40 GET firestore:/config/app',
        '$repo:41 DELETE firestore:/users/{id}',
        '$repo:47 DELETE firestore:/{table}/{id}',
        '$repo:49 GET firestore:/users',
        '$repo:51 GET firestore:/**/posts',
        '$repo:55 UPDATE firestore:/{ref}',
      ]..sort(),
    );
    // A collection named only at run time is unresolved.
    expect((map['cov']! as Map)['api'], [12, 10]);
    // A Firestore transaction is not an SQL one.
    expect(listOf(map, 'store'), isEmpty);
  });

  test('a button reaches the Firestore write through the repository', () {
    final map = mapOfFixture('cloud_firestore');
    final trigger = listOf(map, 'trig').single;
    expect(trigger['txt'], 'Add user');
    expect('${trigger['tr']}', contains('firestore:/users'));
  });

  test('lists every Supabase request with its path, and nothing else', () {
    final map = mapOfFixture('supabase_flutter');
    const repo = 'todo_repository.dart';
    expect(
      _requests(map),
      [
        '$repo:11 GET supabase:/todos',
        '$repo:14 ADD supabase:/todos',
        '$repo:18 SET supabase:/todos',
        '$repo:22 UPDATE supabase:/todos',
        '$repo:25 DELETE supabase:/todos',
        '$repo:28 LISTEN supabase:/todos',
        '$repo:30 CALL supabase:/rpc/todo_count',
        '$repo:33 ADD supabase:/storage/attachments',
        '$repo:36 CALL supabase:/auth/signInWithPassword',
        '$repo:38 CALL supabase:/functions/send-mail',
        '$repo:41 GET supabase:/{table}',
      ]..sort(),
    );
    expect((map['cov']! as Map)['api'], [11, 10]);
    expect('${listOf(map, 'trig').single['tr']}', contains('supabase:/todos'));
  });

  test('OpenAPI lists SDK requests as non-HTTP, not as operations', () {
    final map = mapOfFixture('cloud_firestore');
    final document = openApiDocument(
      Atlas(
        meta: AtlasMeta(
          name: 'Demo',
          package: 'demo',
          generatedAt: DateTime(2000),
          toolVersion: '0',
        ),
        map: map,
        code: const {},
        findings: const [],
      ),
    );
    expect(document['paths'], isEmpty);
    expect(document['x-unresolved'], isNull);
    expect(document['x-non-http'], hasLength(12));
  });
}
