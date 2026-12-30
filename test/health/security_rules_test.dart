import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/security_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

Map<String, Object?> _store(String op, String key, {String on = 'prefs'}) => {
  'op': op,
  'k': key,
  'on': on,
  'f': 'lib/store.dart',
  'l': 2,
};

Map<String, Object?> _string(String value) => {
  'f': 'lib/api.dart',
  'strs': [
    {'s': value, 'l': 4},
  ],
};

void main() {
  group('storage-key-read-never-written', () {
    List<Finding> run(List<Map<String, Object?>> ops) => check(
      const StorageKeyReadNeverWrittenRule(),
      project(map: {'store': ops}),
    );

    test('reports a read with no write', () {
      expect(run([_store('getString', 'theme')]), hasLength(1));
    });

    test('accepts a key passed to an unknown writer', () {
      final context = project(
        files: {'lib/a.dart': "const k = 'theme';\nf() => db.create(k, 1);"},
        map: {
          'store': [_store('getString', 'theme')],
        },
      );
      expect(check(const StorageKeyReadNeverWrittenRule(), context), isEmpty);
    });

    test('leaves database collections alone', () {
      expect(
        run([_store('get', 'objectbox:Task'), _store('get', 'isar:notes')]),
        isEmpty,
      );
    });

    test('accepts a written key', () {
      expect(
        run([_store('getString', 'theme'), _store('setString', 'theme')]),
        isEmpty,
      );
    });
  });

  group('token-stored-unencrypted', () {
    List<Finding> run(String receiver) => check(
      const TokenStoredUnencryptedRule(),
      project(
        map: {
          'store': [_store('setString', 'access_token', on: receiver)],
        },
      ),
    );

    test('reports a token in preferences', () {
      expect(run('prefs'), hasLength(1));
    });

    test('accepts secure storage', () {
      expect(run('secureStorage'), isEmpty);
    });
  });

  group('sensitive-data-logged', () {
    List<Finding> run(String argument) => check(
      const SensitiveDataLoggedRule(),
      project(files: {'lib/a.dart': 'f(token) { print($argument); }'}),
    );

    test('reports a logged token', () {
      expect(run(r"'got $token'"), hasLength(1));
    });

    test('accepts a null check', () {
      expect(run(r"'got ${token != null}'"), isEmpty);
    });
  });

  group('cleartext-http-url', () {
    List<Finding> run(String url) =>
        check(const CleartextHttpUrlRule(), project(ir: [_string(url)]));

    test('reports a remote http address', () {
      expect(places(run('http://api.example.com').single), ['lib/api.dart:4']);
    });

    test('accepts an XML namespace', () {
      expect(run('http://www.w3.org/2000/svg'), isEmpty);
    });
  });

  group('local-server-url', () {
    List<Finding> run(String url) =>
        check(const LocalServerUrlRule(), project(ir: [_string(url)]));

    test('reports a private address', () {
      expect(run('http://192.168.0.4:8080'), hasLength(1));
    });

    test('accepts a public host', () {
      expect(run('https://api.example.com'), isEmpty);
    });
  });
}
