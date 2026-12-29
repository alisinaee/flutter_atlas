import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('reads android manifest, gradle and ios plist', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'android/app/src/main/AndroidManifest.xml': '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.CAMERA"/>
<application android:label="Demo"><activity android:name=".MainActivity"><intent-filter><data android:host="demo.example.com"/></intent-filter></activity></application></manifest>''',
      'android/app/build.gradle':
          'android { defaultConfig { applicationId "com.acme.demo"\n minSdkVersion 21 } }\n',
      'ios/Runner/Info.plist': '''<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleDisplayName</key><string>Demo iOS</string><key>NSCameraUsageDescription</key><string>Scan</string></dict></plist>''',
      'lib/main.dart': 'class A {}\n',
    });

    expect(map['has'], containsPair('android', true));
    expect(map['has'], containsPair('ios', true));
    expect(map['has'], containsPair('web', false));
    final plat = map['plat'] as Map;
    final android = plat['android'] as Map;
    expect(android['name'], 'Demo');
    expect(android['id'], 'com.acme.demo');
    expect(android['perm'], ['INTERNET', 'CAMERA']);
    expect(android['links'], ['demo.example.com']);
    final ios = plat['ios'] as Map;
    expect(ios['name'], 'Demo iOS');
    expect(ios['perm'], [
      {'k': 'NSCameraUsageDescription', 'v': 'Scan'},
    ]);
  });

  test('platform branches in code are listed and counted', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/main.dart': r'''
import 'dart:io';

void run() {
  if (Platform.isIOS) {}
  if (Platform.isIOS) {}
}
''',
    });

    expect(map['pbc'], containsPair('Platform.isIOS', 2));
    expect(map['npb'], 2);
    expect(listOf(map, 'pb').first['r'], 'Platform.isIOS');
  });
}
