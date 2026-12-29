import 'package:flutter_atlas/src/health/navigation_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

Map<String, Object?> _screens(String? arg) => {
  'id': 'ProfileScreen',
  'kind': 'screen',
  'arg': arg,
  'route': '/profile',
  'f': 'lib/profile.dart',
  'l': 3,
};

Map<String, Object?> _edge({String? arg}) => {
  'b': 'ProfileScreen',
  'how': 'pushNamed',
  'f': 'lib/home.dart',
  'l': 7,
  'arg': arg,
};

void main() {
  group('route-missing-argument', () {
    test('reports a call without the required argument', () {
      final findings = check(
        const RouteMissingArgumentRule(),
        project(
          map: {
            'screens': [_screens('User')],
            'edges': [_edge()],
          },
        ),
      );
      expect(places(findings.single), ['lib/home.dart:7']);
    });

    test('accepts a nullable argument type', () {
      final context = project(
        map: {
          'screens': [_screens('User?')],
          'edges': [_edge()],
        },
      );
      expect(check(const RouteMissingArgumentRule(), context), isEmpty);
    });
  });

  group('route-argument-type', () {
    test('reports an unrelated literal type', () {
      final context = project(
        map: {
          'screens': [_screens('int')],
          'edges': [_edge(arg: "'seven'")],
        },
      );
      expect(check(const RouteArgumentTypeRule(), context), hasLength(1));
    });

    test('accepts a subtype', () {
      final context = project(
        map: {
          'screens': [_screens('num')],
          'edges': [_edge(arg: '7')],
        },
      );
      expect(check(const RouteArgumentTypeRule(), context), isEmpty);
    });
  });

  group('route-not-registered', () {
    Map<String, Object?> call(String route) => irMethod('lib/home.dart', [
      {
        'n': 'pushNamed',
        't': 'Navigator',
        'l': 4,
        'pa': ['context', "'$route'"],
      },
    ]);

    test('reports an unknown literal route', () {
      final context = project(
        ir: [call('/settings')],
        map: {
          'screens': [_screens(null)],
        },
      );
      expect(check(const RouteNotRegisteredRule(), context), hasLength(1));
    });

    test('accepts a registered route', () {
      final context = project(
        ir: [call('/profile')],
        map: {
          'screens': [_screens(null)],
        },
      );
      expect(check(const RouteNotRegisteredRule(), context), isEmpty);
    });
  });

  group('screen-without-entry', () {
    test('notes a screen nothing navigates to', () {
      final context = project(
        map: {
          'screens': [_screens(null)],
        },
      );
      expect(check(const ScreenWithoutEntryRule(), context), hasLength(1));
    });

    test('stays silent while some navigation is unresolved', () {
      final context = project(
        map: {
          'screens': [_screens(null)],
          'unres': [
            {'f': 'lib/home.dart', 'l': 2},
          ],
        },
      );
      expect(check(const ScreenWithoutEntryRule(), context), isEmpty);
    });
  });
}
