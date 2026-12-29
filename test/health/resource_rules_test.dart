import 'package:flutter_atlas/src/health/resource_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

Map<String, Object?> _load(String path) => irMethod('lib/page.dart', [
  {'n': 'asset', 't': 'Image', 's': path, 'l': 3},
]);

const _pubspec = 'flutter:\n  assets:\n    - assets/img/\n';

void main() {
  group('translations-incomplete', () {
    Map<String, Object?> i18n(int count) => {
      'i18n': {
        'total': 10,
        'langs': [
          {'c': 'de', 'n': count},
        ],
      },
    };

    test('notes a locale under 90%', () {
      final context = project(map: i18n(5));
      expect(check(const TranslationsIncompleteRule(), context), hasLength(1));
    });

    test('accepts 90%', () {
      final context = project(map: i18n(9));
      expect(check(const TranslationsIncompleteRule(), context), isEmpty);
    });
  });

  group('asset-not-declared', () {
    test('reports a path outside the declared folders', () {
      final context = project(
        files: {'pubspec.yaml': _pubspec},
        ir: [_load('assets/icons/a.png')],
      );
      expect(check(const AssetNotDeclaredRule(), context), hasLength(1));
    });

    test('accepts a file in a declared folder', () {
      final context = project(
        files: {'pubspec.yaml': _pubspec},
        ir: [_load('assets/img/a.png')],
      );
      expect(check(const AssetNotDeclaredRule(), context), isEmpty);
    });
  });

  group('asset loads with a fallback', () {
    test('accepts a font file declared under fonts', () {
      final context = project(
        files: {
          'pubspec.yaml':
              'flutter:\n  fonts:\n    - family: A\n      fonts:\n'
              '        - asset: assets/fonts/a.ttf\n',
        },
        ir: [_load('assets/fonts/a.ttf')],
      );
      expect(check(const AssetNotDeclaredRule(), context), isEmpty);
    });

    test('accepts a load inside try with a catch', () {
      final context = project(
        files: {
          'pubspec.yaml': _pubspec,
          'assets/img/b.png': '',
          'lib/page.dart':
              'f() async {\n  try {\n'
              "    Image.asset('assets/boot/a.json');\n"
              '  } catch (_) {}\n}',
        },
        ir: [_load('assets/boot/a.json')],
      );
      expect(check(const AssetNotDeclaredRule(), context), isEmpty);
      expect(check(const AssetMissingOnDiskRule(), context), isEmpty);
    });

    test('accepts a missing file that git ignores', () {
      final context = project(
        files: {
          'pubspec.yaml': _pubspec,
          'assets/img/b.png': '',
          '.gitignore': '/assets/img/*.png\n',
        },
        ir: [_load('assets/img/a.png')],
      );
      expect(check(const AssetMissingOnDiskRule(), context), isEmpty);
    });
  });

  group('asset-missing-on-disk', () {
    test('reports a path with no file', () {
      final context = project(
        files: {'pubspec.yaml': _pubspec, 'assets/img/b.png': ''},
        ir: [_load('assets/img/a.png')],
      );
      expect(check(const AssetMissingOnDiskRule(), context), hasLength(1));
    });

    test('accepts a resolution variant', () {
      final context = project(
        files: {'pubspec.yaml': _pubspec, 'assets/img/2.0x/a.png': ''},
        ir: [_load('assets/img/a.png')],
      );
      expect(check(const AssetMissingOnDiskRule(), context), isEmpty);
    });
  });
}
