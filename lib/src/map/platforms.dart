/// Extracts platform configuration (Android, iOS, macOS), enabled platform
/// directories, and platform-conditional branches in Dart code.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import 'ir_types.dart';
import 'plist_reader.dart';
import 'symbol_index.dart';

/// Parsed Android manifest and Gradle metadata.
class AndroidPlatformInfo {
  const AndroidPlatformInfo({
    required this.name,
    required this.applicationId,
    required this.minSdk,
    required this.permissions,
    required this.debugPermissions,
    required this.links,
    required this.components,
  });

  final String name;
  final String applicationId;
  final String minSdk;
  final List<String> permissions;
  final List<String> debugPermissions;
  final List<String> links;
  final List<String> components;
}

/// An iOS `NS*UsageDescription` permission entry.
class IosPermission {
  const IosPermission({required this.key, required this.description});

  final String key;
  final String description;
}

/// Parsed iOS Info.plist, entitlements, Xcode project, and extension targets.
class IosPlatformInfo {
  const IosPlatformInfo({
    required this.name,
    required this.bundleId,
    required this.minVersion,
    required this.permissions,
    required this.links,
    required this.backgroundModes,
    required this.entitlements,
    required this.extensions,
  });

  final String? name;
  final String bundleId;
  final String minVersion;
  final List<IosPermission> permissions;
  final List<String> links;
  final List<String> backgroundModes;
  final List<String> entitlements;
  final List<String> extensions;
}

/// Parsed macOS entitlements and deployment target.
class MacosPlatformInfo {
  const MacosPlatformInfo({
    required this.entitlements,
    required this.minVersion,
  });

  final List<String> entitlements;
  final String minVersion;
}

/// A platform-conditional check in Dart code (e.g. `kIsWeb`, `Platform.isIOS`).
class PlatformBranch {
  const PlatformBranch({
    required this.ref,
    required this.file,
    required this.line,
    required this.ownerClass,
    required this.sourceLine,
  });

  final String ref;
  final String file;
  final int line;
  final String ownerClass;
  final String sourceLine;
}

/// Combined platform analysis output.
class PlatformAnalysis {
  const PlatformAnalysis({
    required this.hasPlatform,
    required this.android,
    required this.ios,
    required this.macos,
    required this.allBranches,
    required this.branchCounts,
  });

  final Map<String, bool> hasPlatform;
  final AndroidPlatformInfo android;
  final IosPlatformInfo ios;
  final MacosPlatformInfo? macos;
  final List<PlatformBranch> allBranches;
  final Map<String, int> branchCounts;
}

/// Inspects platform folders, manifests, plists, Gradle/Xcode files, and
/// platform branch references across the IR.
PlatformAnalysis analyzePlatforms({
  required SymbolIndex index,
  required Map<String, String> sourceByFile,
  required String projectRoot,
}) {
  final hasPlatform = <String, bool>{
    for (final name in _platformDirs)
      name: Directory(p.join(projectRoot, name)).existsSync(),
  };

  final android = _readAndroid(projectRoot);
  final ios = _readIos(projectRoot);
  final macos = hasPlatform['macos'] == true ? _readMacos(projectRoot) : null;

  final helperClasses = index.findPlatformHelperClasses();
  final helperAlts = helperClasses.isEmpty
      ? ''
      : '|(?:${helperClasses.map(RegExp.escape).join('|')})\\.is\\w+';
  final branchPattern = RegExp(
    '^(?:kIsWeb|Platform\\.is\\w+|TargetPlatform\\.\\w+$helperAlts)\$',
  );

  final dedupBranches = <(String, String, int), PlatformBranch>{};
  for (final ref in index.refs) {
    if (!branchPattern.hasMatch(ref.ref)) continue;
    final fileSrc = sourceByFile[ref.file] ?? '';
    final lines = fileSrc.split('\n');
    final snippet = (ref.line >= 1 && ref.line <= lines.length)
        ? takePrefix(lines[ref.line - 1].trim(), 130)
        : '';
    final branch = PlatformBranch(
      ref: ref.ref,
      file: ref.file,
      line: ref.line,
      ownerClass: nonEmpty(ref.enclosingClass) != null
          ? index.ownerWidget(ref.enclosingClass!)
          : '',
      sourceLine: snippet,
    );
    dedupBranches.putIfAbsent((
      branch.ref,
      branch.file,
      branch.line,
    ), () => branch);
  }

  final allBranches = dedupBranches.values.toList();
  final counts = <String, int>{};
  for (final b in allBranches) {
    counts[b.ref] = (counts[b.ref] ?? 0) + 1;
  }

  return PlatformAnalysis(
    hasPlatform: hasPlatform,
    android: android,
    ios: ios,
    macos: macos,
    allBranches: allBranches,
    branchCounts: counts,
  );
}

AndroidPlatformInfo _readAndroid(String projectRoot) {
  final mainManifest = _stripXmlComments(
    _readFileOrEmpty(projectRoot, 'android/app/src/main/AndroidManifest.xml'),
  );
  final debugManifest = _stripXmlComments(
    _readFileOrEmpty(projectRoot, 'android/app/src/debug/AndroidManifest.xml'),
  );
  final gradle =
      _readFileOrEmpty(projectRoot, 'android/app/build.gradle') +
      _readFileOrEmpty(projectRoot, 'android/app/build.gradle.kts');

  String gradleValue(String key) {
    final m = RegExp('$key\\s*=?\\s*"?([\\w.]+)').firstMatch(gradle);
    return m?.group(1) ?? '';
  }

  final labelMatch = _androidLabelPattern.firstMatch(mainManifest);
  final perms = [
    for (final m in _androidPermPattern.allMatches(mainManifest))
      m.group(1)!.split('.').last,
  ];
  final debugPerms = [
    for (final m in _androidPermPattern.allMatches(debugManifest))
      m.group(1)!.split('.').last,
  ];

  final hosts = {
    for (final m in _androidHostPattern.allMatches(mainManifest)) m.group(1)!,
  }.toList()..sort();
  final schemes = {
    for (final m in _androidSchemePattern.allMatches(mainManifest)) m.group(1)!,
  }.toList()..sort();
  final links = <String>[
    ...hosts,
    for (final s in schemes)
      if (s != 'http' && s != 'https') '$s://',
  ];

  final components = [
    for (final m in _androidCompPattern.allMatches(mainManifest))
      m.group(1)!.split('.').last,
  ];

  return AndroidPlatformInfo(
    name: labelMatch?.group(1) ?? '',
    applicationId: gradleValue('applicationId'),
    minSdk: gradleValue('minSdk'),
    permissions: perms,
    debugPermissions: debugPerms,
    links: links,
    components: components,
  );
}

IosPlatformInfo _readIos(String projectRoot) {
  final infoPlist = parseXmlPlist(
    _readFileOrEmpty(projectRoot, 'ios/Runner/Info.plist'),
  );
  final entitlements = parseXmlPlist(
    _readFileOrEmpty(projectRoot, 'ios/Runner/Runner.entitlements'),
  );
  final pbxproj = _readFileOrEmpty(
    projectRoot,
    'ios/Runner.xcodeproj/project.pbxproj',
  );

  final displayName =
      nonEmpty(_asString(infoPlist['CFBundleDisplayName'])) ??
      _asString(infoPlist['CFBundleName']);
  final bundleId = _bundleIdPattern.firstMatch(pbxproj)?.group(1) ?? '';
  final minVersion = _iosDeployPattern.firstMatch(pbxproj)?.group(1) ?? '';

  final permissions = <IosPermission>[
    for (final entry in infoPlist.entries)
      if (entry.key.endsWith('UsageDescription') && entry.value is String)
        IosPermission(key: entry.key, description: entry.value! as String),
  ];

  final links = <String>[];
  final urlTypes = infoPlist['CFBundleURLTypes'];
  if (urlTypes is List<Object?>) {
    for (final item in urlTypes) {
      if (item is Map<String, Object?>) {
        final schemes = item['CFBundleURLSchemes'];
        if (schemes is List<Object?>) {
          for (final scheme in schemes) {
            if (scheme is String) links.add('$scheme://');
          }
        }
      }
    }
  }
  final domains = entitlements['com.apple.developer.associated-domains'];
  if (domains is List<Object?>) {
    for (final d in domains) {
      if (d is String) links.add(d);
    }
  }

  final bgModes = <String>[];
  final rawBg = infoPlist['UIBackgroundModes'];
  if (rawBg is List<Object?>) {
    for (final mode in rawBg) {
      if (mode is String) bgModes.add(mode);
    }
  }

  final extensions = <String>[];
  final iosDir = Directory(p.join(projectRoot, 'ios'));
  if (iosDir.existsSync()) {
    final entries = iosDir.listSync(followLinks: false)
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final entry in entries) {
      if (entry is! Directory) continue;
      final plistFile = File(p.join(entry.path, 'Info.plist'));
      if (plistFile.existsSync() && !plistFile.path.contains('Runner')) {
        extensions.add(p.basename(entry.path));
      }
    }
  }

  return IosPlatformInfo(
    name: displayName,
    bundleId: bundleId,
    minVersion: minVersion,
    permissions: permissions,
    links: links,
    backgroundModes: bgModes,
    entitlements: _flattenEntitlements(entitlements),
    extensions: extensions,
  );
}

MacosPlatformInfo _readMacos(String projectRoot) {
  final entitlements = parseXmlPlist(
    _readFileOrEmpty(projectRoot, 'macos/Runner/Release.entitlements'),
  );
  final pbxproj = _readFileOrEmpty(
    projectRoot,
    'macos/Runner.xcodeproj/project.pbxproj',
  );
  final minVersion = _macosDeployPattern.firstMatch(pbxproj)?.group(1) ?? '';
  return MacosPlatformInfo(
    entitlements: _flattenEntitlements(entitlements),
    minVersion: minVersion,
  );
}

List<String> _flattenEntitlements(Map<String, Object?> entitlements) {
  return [
    for (final key in entitlements.keys)
      key.contains('apple') ? key.split('.').last : key,
  ]..sort();
}

String _stripXmlComments(String xml) => xml.replaceAll(_xmlCommentPattern, '');

String _readFileOrEmpty(String projectRoot, String relPath) {
  final file = File(p.join(projectRoot, relPath));
  if (!file.existsSync()) return '';
  try {
    return file.readAsStringSync();
  } catch (_) {
    return String.fromCharCodes(file.readAsBytesSync());
  }
}

String? _asString(Object? value) => value is String ? value : null;

const List<String> _platformDirs = [
  'android',
  'ios',
  'web',
  'macos',
  'windows',
  'linux',
];

final RegExp _xmlCommentPattern = RegExp(r'<!--.*?-->', dotAll: true);
final RegExp _androidLabelPattern = RegExp(r'android:label="([^"]+)"');
final RegExp _androidPermPattern = RegExp(
  r'uses-permission[^>]*android:name="([^"]+)"',
);
final RegExp _androidHostPattern = RegExp(r'android:host="([^"]+)"');
final RegExp _androidSchemePattern = RegExp(r'android:scheme="([^"]+)"');
final RegExp _androidCompPattern = RegExp(
  r'<(?:service|receiver|provider)[^>]*android:name="([^"]+)"',
  dotAll: true,
);
final RegExp _bundleIdPattern = RegExp(
  r'PRODUCT_BUNDLE_IDENTIFIER = "?([\w.\-]+)',
);
final RegExp _iosDeployPattern = RegExp(
  r'IPHONEOS_DEPLOYMENT_TARGET = ([\d.]+)',
);
final RegExp _macosDeployPattern = RegExp(
  r'MACOSX_DEPLOYMENT_TARGET = ([\d.]+)',
);
