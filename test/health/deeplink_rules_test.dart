import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/deeplink_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

String _manifest(String data, {String meta = ''}) =>
    '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <application>
    <activity android:name=".MainActivity">
      $meta
      <intent-filter>
        <action android:name="android.intent.action.VIEW"/>
        <category android:name="android.intent.category.BROWSABLE"/>
        <data android:scheme="https" android:host="example.com"/>
        $data
      </intent-filter>
    </activity>
  </application>
</manifest>
''';

const _router = '''
class Paths { static const item = 'item'; }
final router = GoRouter(routes: [
  GoRoute(path: '/', routes: [
    GoRoute(path: Paths.item),
    GoRoute(path: 'user/:id'),
  ]),
]);
''';

List<Finding> _run(
  String data, {
  String router = _router,
  String pubspec = 'dependencies:\n  go_router: any\n',
  String meta = '',
}) => check(
  const DeeplinkRouteMismatchRule(),
  project(
    files: {
      'pubspec.yaml': pubspec,
      'android/app/src/main/AndroidManifest.xml': _manifest(data, meta: meta),
      'lib/a.dart': router,
    },
  ),
);

String _path(String value, [String attribute = 'path']) =>
    '<data android:$attribute="$value"/>';

void main() {
  test('reports a path that no route matches', () {
    final finding = _run(_path('/shop', 'pathPrefix')).single;
    expect(
      finding.title,
      'Link pathPrefix "/shop" on example.com matches no route',
    );
    expect(places(finding), [
      'android/app/src/main/AndroidManifest.xml:9',
      'lib/a.dart:2',
    ]);
  });

  test('accepts paths a route can show', () {
    for (final data in [
      _path('/item'),
      _path('/it', 'pathPrefix'),
      _path('/user/7'),
      _path('/user/', 'pathPrefix'),
      _path('/user/.*', 'pathPattern'),
      _path('/item/.*', 'pathPattern'),
    ]) {
      expect(_run(data), isEmpty, reason: data);
    }
  });

  test('reads a MaterialApp route map', () {
    const app = "final a = MaterialApp(routes: {'/item': (_) => Item()});";
    expect(_run(_path('/item'), router: app), isEmpty);
    expect(_run(_path('/shop'), router: app), hasLength(1));
  });

  test('is silent when links or routes cannot be read', () {
    final shop = _path('/shop');
    expect(_run(shop, pubspec: 'dependencies:\n  app_links: any\n'), isEmpty);
    expect(
      _run(
        shop,
        meta:
            '<meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>',
      ),
      isEmpty,
    );
    for (final router in [
      _router.replaceFirst('Paths.item', 'itemPath()'),
      _router.replaceFirst('GoRouter(', 'GoRouter(redirect: go, '),
      _router.replaceFirst("GoRoute(path: 'user/:id')", 'userRoute'),
      "$_router\nfinal other = GoRoute(path: 'shop');",
      "$_router\nfinal a = MaterialApp(onGenerateRoute: make);",
      "$_router\nclass AppRoute extends GoRoute {}",
    ]) {
      expect(_run(shop, router: router), isEmpty, reason: router);
    }
  });
}
