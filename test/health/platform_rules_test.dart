import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/platform_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

const _internet =
    '<uses-permission android:name="android.permission.INTERNET"/>';
const _api = {
  'api': [
    {'f': 'lib/api.dart', 'l': 1},
  ],
};

String _manifest(String body) =>
    '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
    '\n$body\n</manifest>';

Map<String, Object?> _imports(String package) => {
  'f': 'lib/a.dart',
  'imports': ['package:$package/$package.dart'],
};

Map<String, Object?> _packages(String name) => {
  'pk': [
    {'n': name, 'imp': 1},
  ],
};

void main() {
  group('android-permission-missing-in-release', () {
    List<Finding> run(String main) => check(
      const AndroidPermissionMissingInReleaseRule(),
      project(
        files: {
          'android/app/src/main/AndroidManifest.xml': _manifest(main),
          'android/app/src/debug/AndroidManifest.xml': _manifest(_internet),
        },
        map: _api,
      ),
    );

    test('reports a debug-only permission', () {
      expect(
        places(run('').single),
        contains('android/app/src/debug/AndroidManifest.xml:2'),
      );
    });

    test('accepts one a dependency manifest merges in', () {
      final cache = project(
        files: {
          'hosted/pub.dev/push-1.0.0/android/src/main/AndroidManifest.xml':
              _manifest(_internet),
        },
      ).projectRoot;
      final context = project(
        files: {
          'android/app/src/main/AndroidManifest.xml': _manifest(''),
          'android/app/src/debug/AndroidManifest.xml': _manifest(_internet),
          'pubspec.lock':
              'packages:\n  push:\n    source: hosted\n'
              '    version: "1.0.0"\n',
        },
        map: _api,
        pubCache: cache,
      );
      const rule = AndroidPermissionMissingInReleaseRule();
      expect(check(rule, context), isEmpty);
    });

    test('accepts one the main manifest declares', () {
      expect(run(_internet), isEmpty);
    });
  });

  group('ios-usage-description-missing', () {
    List<Finding> run(String plist) => check(
      const IosUsageDescriptionMissingRule(),
      project(
        files: {'ios/Runner/Info.plist': '<plist><dict>$plist</dict></plist>'},
        ir: [_imports('camera')],
        map: _packages('camera'),
      ),
    );

    test('reports a missing camera description', () {
      expect(run('').single.title, contains('NSCameraUsageDescription'));
    });

    test('accepts a filled description', () {
      expect(
        run('<key>NSCameraUsageDescription</key><string>Scan</string>'),
        isEmpty,
      );
    });
  });

  group('macos-network-entitlement-missing', () {
    List<Finding> run(String extra) => check(
      const MacosNetworkEntitlementMissingRule(),
      project(
        files: {
          'macos/Runner/Release.entitlements':
              '<plist><dict><key>com.apple.security.app-sandbox</key><true/>'
              '$extra</dict></plist>',
        },
        map: _api,
      ),
    );

    test('only notes an untouched template runner', () {
      expect(run('').single.severity, Severity.note);
    });

    test('raises a risk when the runner was customised', () {
      final extra =
          '<key>com.apple.security.files.user-selected.read-only</key>'
          '<true/>';
      expect(run(extra).single.severity, Severity.risk);
    });

    test('accepts the client entitlement', () {
      expect(
        run('<key>com.apple.security.network.client</key><true/>'),
        isEmpty,
      );
    });
  });

  group('plugin-unsupported-platform', () {
    List<Finding> run(String platforms) {
      final cache = project(
        files: {
          'hosted/pub.dev/cam-1.0.0/pubspec.yaml':
              'flutter:\n  plugin:\n    platforms: {$platforms}\n',
        },
      ).projectRoot;
      return check(
        const PluginUnsupportedPlatformRule(),
        project(
          files: {
            'pubspec.lock':
                'packages:\n  cam:\n    source: hosted\n'
                '    version: "1.0.0"\n',
          },
          ir: [_imports('cam')],
          map: {
            ..._packages('cam'),
            'has': {'android': true, 'web': true},
          },
          pubCache: cache,
        ),
      );
    }

    test('reports a platform the plugin does not list', () {
      expect(run('android: {}').single.title, contains('web'));
    });

    test('accepts full support', () {
      expect(run('android: {}, web: {}'), isEmpty);
    });
  });
}
