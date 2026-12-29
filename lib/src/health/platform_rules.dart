import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';
import 'package:yaml/yaml.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'project_files.dart';

/// Reports Android permissions present only in debug or profile manifests and
/// missing from the main (release) manifest.
class AndroidPermissionMissingInReleaseRule extends Rule {
  const AndroidPermissionMissingInReleaseRule();

  @override
  String get id => 'android-permission-missing-in-release';

  @override
  String get summary =>
      'An Android permission is declared in debug or profile manifest but missing from the main manifest.';

  /// Permissions commonly added only to the debug manifest for UI/integration test
  /// harnesses rather than app features.
  static const Set<String> _debugHarnessPermissions = {
    'DISABLE_KEYGUARD',
    'WAKE_LOCK',
    'SYSTEM_ALERT_WINDOW',
  };

  static const Set<String> _externalStoragePlugins = {
    'file_picker',
    'image_picker',
    'image_gallery_saver',
    'image_gallery_saver_plus',
    'gallery_saver',
    'gal',
    'photo_manager',
    'permission_handler',
    'external_path',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    final mainPath = 'android/app/src/main/AndroidManifest.xml';
    final debugPath = 'android/app/src/debug/AndroidManifest.xml';
    final profilePath = 'android/app/src/profile/AndroidManifest.xml';

    final hasAndroid =
        context.enabledPlatforms.contains('android') ||
        context.readFile(mainPath) != null ||
        asMap(asMap(context.map['plat'])?['android']) != null;
    if (!hasAndroid) return const [];

    final mainXml = context.readFile(mainPath);
    final debugXml = context.readFile(debugPath);
    final profileXml = context.readFile(profilePath);

    final mainPerms = <String>{};
    final debugPerms = <String, int>{};
    final profilePerms = <String, int>{};

    if (mainXml != null) {
      mainPerms.addAll(_parseManifestPermissions(mainXml).keys);
      if (debugXml != null) {
        debugPerms.addAll(_parseManifestPermissions(debugXml));
      }
      if (profileXml != null) {
        profilePerms.addAll(_parseManifestPermissions(profileXml));
      }
    } else {
      final androidPlat = asMap(asMap(context.map['plat'])?['android']);
      if (androidPlat == null) return const [];
      mainPerms.addAll(asStringList(androidPlat['perm']));
      for (final perm in asStringList(androidPlat['dbg'])) {
        debugPerms[perm] = 1;
      }
    }

    final nonReleasePerms = <String>{...debugPerms.keys, ...profilePerms.keys};
    final missing = <String>[];
    final evidence = <Evidence>[];

    final importedPackages = _importedPackages(context);
    final usesExternalStorage = importedPackages.any(
      _externalStoragePlugins.contains,
    );

    mainPerms.addAll(_pluginPermissions(context));

    for (final perm in nonReleasePerms) {
      if (mainPerms.contains(perm)) continue;

      final inProfile = profilePerms.containsKey(perm);

      // Flutter templates always include INTERNET in debug/profile manifests for
      // hot reload; only flag it if the app actually makes network/API calls.
      if (perm == 'INTERNET') {
        if (context.apiCalls.isEmpty) continue;
      } else if (!inProfile && _debugHarnessPermissions.contains(perm)) {
        continue;
      } else if (!inProfile &&
          (perm == 'WRITE_EXTERNAL_STORAGE' ||
              perm == 'READ_EXTERNAL_STORAGE') &&
          !usesExternalStorage) {
        continue;
      }

      missing.add(perm);
      if (debugPerms.containsKey(perm)) {
        evidence.add(Evidence(debugPath, debugPerms[perm]!));
      }
      if (profilePerms.containsKey(perm)) {
        evidence.add(Evidence(profilePath, profilePerms[perm]!));
      }
    }

    if (missing.isEmpty) return const [];
    missing.sort();
    evidence.insert(0, Evidence(mainPath, 1));

    final single = missing.length == 1;
    final permList = missing.join(', ');
    final internetNote = single && missing.first == 'INTERNET'
        ? ' The app makes ${context.apiCalls.length} API calls, so release builds will fail to reach the server unless a plugin merges it.'
        : ' Release builds will lack ${single ? 'this permission' : 'these permissions'} unless a plugin merges ${single ? 'it' : 'them'}.';

    return [
      Finding(
        rule: id,
        severity: Severity.risk,
        title: single
            ? 'Android release manifest is missing $permList permission'
            : 'Android release manifest is missing ${missing.length} permissions ($permList)',
        detail:
            '$permList ${single ? 'is' : 'are'} declared in the debug or profile '
            'AndroidManifest.xml but not in the main manifest.$internetNote',
        evidence: dedupeEvidence(evidence),
        fix:
            'Add <uses-permission android:name="android.permission.${missing.first}"/> '
            '${single ? '' : '(and the other required permissions) '}to $mainPath.',
      ),
    ];
  }

  /// Permissions that the manifests of local dependencies merge into the app.
  Set<String> _pluginPermissions(RuleContext context) {
    final result = <String>{};
    for (final dir in context.localPackageDirs.values) {
      final manifest = File(
        p.join(dir, 'android', 'src', 'main', 'AndroidManifest.xml'),
      );
      if (!manifest.existsSync()) continue;
      result.addAll(
        _parseManifestPermissions(manifest.readAsStringSync()).keys,
      );
    }
    return result;
  }

  Map<String, int> _parseManifestPermissions(String xmlSource) {
    final result = <String, int>{};
    try {
      final doc = XmlDocument.parse(xmlSource);
      final lines = xmlSource.split('\n');
      for (final elem in doc.findAllElements('uses-permission')) {
        final fullName =
            elem.getAttribute('android:name') ?? elem.getAttribute('name');
        if (fullName == null || fullName.isEmpty) continue;
        final shortName = fullName.split('.').last;
        final line = _findLineContaining(lines, fullName);
        result.putIfAbsent(shortName, () => line);
      }
    } catch (_) {
      // Malformed XML: stay silent rather than crashing.
    }
    return result;
  }

  int _findLineContaining(List<String> lines, String needle) {
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].contains(needle)) return i + 1;
    }
    return 1;
  }

  Set<String> _importedPackages(RuleContext context) {
    final pkgs = <String>{};
    for (final file in context.ir) {
      for (final imp in asStringList(file['imports'])) {
        if (imp.startsWith('package:')) {
          final slash = imp.indexOf('/');
          if (slash > 8) pkgs.add(imp.substring(8, slash));
        }
      }
    }
    return pkgs;
  }
}

/// Reports missing iOS `NS*UsageDescription` keys in `ios/Runner/Info.plist`
/// for well-known Flutter plugins that require camera, photos, location,
/// microphone, or contacts access.
class IosUsageDescriptionMissingRule extends Rule {
  const IosUsageDescriptionMissingRule();

  @override
  String get id => 'ios-usage-description-missing';

  @override
  String get summary =>
      'An iOS app uses a plugin that requires an NS*UsageDescription key missing from Info.plist.';

  static const List<_IosPermissionRequirement> _alwaysRequired = [
    _IosPermissionRequirement(
      plugins: {
        'camera',
        'mobile_scanner',
        'qr_code_scanner',
        'barcode_scan2',
        'cunning_document_scanner',
        'flutter_barcode_scanner',
      },
      requiredKeys: ['NSCameraUsageDescription'],
      capability: 'camera',
    ),
    _IosPermissionRequirement(
      plugins: {'photo_manager', 'wechat_assets_picker', 'multi_image_picker'},
      requiredKeys: ['NSPhotoLibraryUsageDescription'],
      capability: 'photo library',
    ),
    _IosPermissionRequirement(
      plugins: {
        'image_gallery_saver',
        'image_gallery_saver_plus',
        'gallery_saver',
        'gal',
        'saver_gallery',
      },
      requiredKeys: [
        'NSPhotoLibraryAddUsageDescription',
        'NSPhotoLibraryUsageDescription',
      ],
      capability: 'photo library',
    ),
    _IosPermissionRequirement(
      plugins: {'geolocator', 'location', 'flutter_background_geolocation'},
      requiredKeys: [
        'NSLocationWhenInUseUsageDescription',
        'NSLocationAlwaysAndWhenInUseUsageDescription',
      ],
      capability: 'location',
    ),
    _IosPermissionRequirement(
      plugins: {
        'record',
        'flutter_sound',
        'speech_to_text',
        'audio_waveforms',
        'mic_stream',
        'noise_meter',
      },
      requiredKeys: ['NSMicrophoneUsageDescription'],
      capability: 'microphone',
    ),
    _IosPermissionRequirement(
      plugins: {'flutter_contacts', 'contacts_service', 'fast_contacts'},
      requiredKeys: ['NSContactsUsageDescription'],
      capability: 'contacts',
    ),
  ];

  @override
  Iterable<Finding> run(RuleContext context) {
    const plistPath = 'ios/Runner/Info.plist';
    final hasIos =
        context.enabledPlatforms.contains('ios') ||
        context.readFile(plistPath) != null ||
        asMap(asMap(context.map['plat'])?['ios']) != null;
    if (!hasIos) return const [];

    final presentKeys = _readPresentUsageDescriptions(context, plistPath);
    if (presentKeys == null) return const [];

    final activeDeps = _activeDependencies(context);
    if (activeDeps.isEmpty) return const [];

    final missingByKey = <String, _MissingUsageDesc>{};

    void checkRequirement(
      String plugin,
      List<String> acceptedKeys,
      String capability,
    ) {
      if (acceptedKeys.any(presentKeys.contains)) return;
      final primaryKey = acceptedKeys.first;
      missingByKey
          .putIfAbsent(
            primaryKey,
            () => _MissingUsageDesc(primaryKey, capability),
          )
          .plugins
          .add(plugin);
    }

    for (final req in _alwaysRequired) {
      for (final plugin in req.plugins) {
        if (activeDeps.contains(plugin)) {
          checkRequirement(plugin, req.requiredKeys, req.capability);
        }
      }
    }

    // Conditional plugin checks: only require keys for capabilities actually
    // invoked in code to avoid false positives.
    if (activeDeps.contains('image_picker')) {
      if (_irContainsToken(context, 'ImageSource.camera')) {
        checkRequirement('image_picker', const [
          'NSCameraUsageDescription',
        ], 'camera');
      }
      if (_irContainsToken(context, 'ImageSource.gallery') ||
          _irContainsOp(context, const {'pickMultiImage', 'pickMedia'})) {
        checkRequirement('image_picker', const [
          'NSPhotoLibraryUsageDescription',
        ], 'photo library');
      }
    }

    if (activeDeps.contains('google_maps_flutter')) {
      if (_hasNamedArgTrue(context, 'myLocationEnabled')) {
        checkRequirement('google_maps_flutter', const [
          'NSLocationWhenInUseUsageDescription',
          'NSLocationAlwaysAndWhenInUseUsageDescription',
        ], 'location');
      }
    }

    final findings = <Finding>[];
    for (final item in missingByKey.values) {
      final plugins = item.plugins.toList()..sort();
      final evidence = <Evidence>[
        const Evidence(plistPath, 1),
        for (final pkg in plugins)
          Evidence(
            'pubspec.yaml',
            context.findPubspecLine(pkg, underSection: 'dependencies'),
          ),
      ];
      findings.add(
        Finding(
          rule: id,
          severity: Severity.risk,
          title: 'iOS Info.plist is missing ${item.key}',
          detail:
              'The app uses ${plugins.join(', ')} for ${item.capability} access, '
              'but ${item.key} is missing or empty in $plistPath, which crashes on iOS when accessed.',
          evidence: dedupeEvidence(evidence),
          fix:
              'Add ${item.key} with a user-facing explanation string to $plistPath.',
        ),
      );
    }
    return findings;
  }

  /// Returns the set of non-empty `*UsageDescription` keys in Info.plist,
  /// or `null` if Info.plist data is completely unavailable.
  Set<String>? _readPresentUsageDescriptions(
    RuleContext context,
    String plistPath,
  ) {
    final xml = context.readFile(plistPath);
    if (xml != null) {
      final keys = <String>{};
      try {
        final doc = XmlDocument.parse(xml);
        for (final dict in doc.findAllElements('dict')) {
          final children = dict.children.whereType<XmlElement>().toList();
          for (var i = 0; i + 1 < children.length; i++) {
            final elem = children[i];
            if (elem.name.local == 'key') {
              final k = elem.innerText.trim();
              if (k.endsWith('UsageDescription')) {
                final val = children[i + 1];
                if (val.name.local == 'string' &&
                    val.innerText.trim().isNotEmpty) {
                  keys.add(k);
                }
              }
            }
          }
        }
        return keys;
      } catch (_) {
        return null;
      }
    }

    final iosPlat = asMap(asMap(context.map['plat'])?['ios']);
    if (iosPlat == null) return null;
    final keys = <String>{};
    for (final entry in asMapList(iosPlat['perm'])) {
      final k = asString(entry['k']);
      final v = asString(entry['v'])?.trim() ?? '';
      if (k != null && k.endsWith('UsageDescription') && v.isNotEmpty) {
        keys.add(k);
      }
    }
    return keys;
  }

  Set<String> _activeDependencies(RuleContext context) {
    final active = <String>{};
    final hasIr = context.ir.isNotEmpty;
    final imported = <String>{};
    for (final file in context.ir) {
      for (final imp in asStringList(file['imports'])) {
        if (imp.startsWith('package:')) {
          final slash = imp.indexOf('/');
          if (slash > 8) imported.add(imp.substring(8, slash));
        }
      }
    }

    if (context.packages.isNotEmpty) {
      for (final pkg in context.packages) {
        if (asBool(pkg['dev'])) continue;
        final name = asString(pkg['n']);
        if (name == null) continue;
        final impCount = asInt(pkg['imp']);
        if (!hasIr ||
            (impCount != null && impCount > 0) ||
            imported.contains(name)) {
          active.add(name);
        }
      }
    } else {
      final deps = asMap(context.pubspecYaml?['dependencies']);
      if (deps != null) {
        for (final name in deps.keys) {
          if (!hasIr || imported.contains(name)) active.add(name);
        }
      }
    }
    return active;
  }

  bool _irContainsToken(RuleContext context, String token) {
    for (final file in context.ir) {
      for (final r in asMapList(file['refs'])) {
        if (asString(r['r']) == token) return true;
      }
      final path = asString(file['f']);
      if (path != null) {
        final src = context.readFile(path);
        if (src != null && src.contains(token)) return true;
      }
    }
    return false;
  }

  bool _irContainsOp(RuleContext context, Set<String> opNames) {
    for (final file in context.ir) {
      for (final cls in asMapList(file['classes'])) {
        for (final m in asMapList(cls['m'])) {
          for (final op in asMapList(m['ops'])) {
            if (opNames.contains(asString(op['n']))) return true;
          }
        }
      }
    }
    return false;
  }

  bool _hasNamedArgTrue(RuleContext context, String argName) {
    for (final file in context.ir) {
      for (final cls in asMapList(file['classes'])) {
        for (final m in asMapList(cls['m'])) {
          for (final op in asMapList(m['ops'])) {
            final na = asMap(op['na']);
            if (asString(na?[argName])?.trim() == 'true') return true;
          }
        }
      }
    }
    return false;
  }
}

class _IosPermissionRequirement {
  const _IosPermissionRequirement({
    required this.plugins,
    required this.requiredKeys,
    required this.capability,
  });

  final Set<String> plugins;
  final List<String> requiredKeys;
  final String capability;
}

class _MissingUsageDesc {
  _MissingUsageDesc(this.key, this.capability);

  final String key;
  final String capability;
  final Set<String> plugins = {};
}

/// Reports sandboxed macOS builds that make network requests without the
/// `com.apple.security.network.client` entitlement.
class MacosNetworkEntitlementMissingRule extends Rule {
  const MacosNetworkEntitlementMissingRule();

  @override
  String get id => 'macos-network-entitlement-missing';

  @override
  String get summary =>
      'A sandboxed macOS app makes network requests without com.apple.security.network.client in its entitlements.';

  @override
  Iterable<Finding> run(RuleContext context) {
    const releasePath = 'macos/Runner/Release.entitlements';
    const debugPath = 'macos/Runner/DebugProfile.entitlements';

    final hasMacos =
        context.enabledPlatforms.contains('macos') ||
        context.readFile(releasePath) != null ||
        asMap(asMap(context.map['plat'])?['macos']) != null;
    if (!hasMacos) return const [];

    // Stay silent if the app does not make any resolved network calls.
    if (context.apiCalls.isEmpty) return const [];

    final missingFiles = <Evidence>[];
    final releaseXml = context.readFile(releasePath);
    final debugXml = context.readFile(debugPath);

    if (releaseXml != null || debugXml != null) {
      if (releaseXml != null) {
        final ent = _parseEntitlements(releaseXml);
        if (ent != null &&
            ent['com.apple.security.app-sandbox'] == true &&
            ent['com.apple.security.network.client'] != true) {
          missingFiles.add(const Evidence(releasePath, 1));
        }
      }
      if (debugXml != null) {
        final ent = _parseEntitlements(debugXml);
        if (ent != null &&
            ent['com.apple.security.app-sandbox'] == true &&
            ent['com.apple.security.network.client'] != true) {
          missingFiles.add(const Evidence(debugPath, 1));
        }
      }
    } else {
      final macosPlat = asMap(asMap(context.map['plat'])?['macos']);
      if (macosPlat == null) return const [];
      final ents = asStringList(macosPlat['ent']);
      final sandboxed =
          ents.contains('app-sandbox') ||
          ents.contains('com.apple.security.app-sandbox');
      final hasClient =
          ents.contains('client') ||
          ents.contains('com.apple.security.network.client');
      if (sandboxed && !hasClient) {
        missingFiles.add(const Evidence(releasePath, 1));
      }
    }

    if (missingFiles.isEmpty) return const [];

    return [
      Finding(
        rule: id,
        severity: _usesMacos(context) ? Severity.risk : Severity.note,
        title: 'macOS entitlements are missing network client access',
        detail:
            'The macOS app enables App Sandbox and makes ${context.apiCalls.length} '
            'API calls, but com.apple.security.network.client is not enabled, so outbound requests fail.',
        evidence: dedupeEvidence(missingFiles),
        fix:
            'Add <key>com.apple.security.network.client</key><true/> to the macOS entitlements file(s).',
      ),
    ];
  }

  /// Keys a freshly created Flutter macOS runner already has.
  static const Set<String> _templateEntitlements = {
    'com.apple.security.app-sandbox',
    'com.apple.security.cs.allow-jit',
    'com.apple.security.network.server',
  };

  /// Whether someone has set up the macOS runner beyond the template.
  bool _usesMacos(RuleContext context) {
    for (final name in const ['Release', 'DebugProfile']) {
      final xml = context.readFile('macos/Runner/$name.entitlements');
      final keys = xml == null ? null : _parseEntitlements(xml)?.keys;
      if (keys != null && !keys.every(_templateEntitlements.contains)) {
        return true;
      }
    }
    final plist = context.readFile('macos/Runner/Info.plist');
    return plist != null && plist.contains('UsageDescription</key>');
  }

  Map<String, bool>? _parseEntitlements(String xmlSource) {
    try {
      final doc = XmlDocument.parse(xmlSource);
      final result = <String, bool>{};
      for (final dict in doc.findAllElements('dict')) {
        final children = dict.children.whereType<XmlElement>().toList();
        for (var i = 0; i + 1 < children.length; i++) {
          if (children[i].name.local == 'key') {
            final k = children[i].innerText.trim();
            final valTag = children[i + 1].name.local;
            if (valTag == 'true') {
              result[k] = true;
            } else if (valTag == 'false') {
              result[k] = false;
            }
          }
        }
      }
      return result;
    } catch (_) {
      return null;
    }
  }
}

/// Reports plugins whose locally cached `pubspec.yaml` declares a platform list
/// missing one or more platforms enabled by the app, when usages are not
/// guarded by platform checks.
class PluginUnsupportedPlatformRule extends Rule {
  const PluginUnsupportedPlatformRule();

  @override
  String get id => 'plugin-unsupported-platform';

  @override
  String get summary =>
      'An imported plugin does not support one or more platforms enabled by the project.';

  static const Set<String> _knownPlatforms = {
    'android',
    'ios',
    'web',
    'macos',
    'windows',
    'linux',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    final enabled = context.enabledPlatforms.intersection(_knownPlatforms);
    if (enabled.isEmpty) return const [];

    // A platform check anywhere in the project may guard a call site that is
    // not in the importing file, so stay silent for platform-aware projects.
    if (_projectChecksPlatform(context)) return const [];

    final pkgLocations = context.localPackageDirs;
    if (pkgLocations.isEmpty) return const [];

    // Find files importing each direct non-dev dependency.
    final importersByPkg = <String, List<String>>{};
    for (final file in context.ir) {
      final filePath = asString(file['f']);
      if (filePath == null) continue;
      for (final imp in asStringList(file['imports'])) {
        if (!imp.startsWith('package:')) continue;
        final slash = imp.indexOf('/');
        if (slash <= 8) continue;
        final pkg = imp.substring(8, slash);
        (importersByPkg[pkg] ??= []).add(filePath);
      }
    }

    final directDeps = _directNonDevDeps(context);
    final findings = <Finding>[];

    for (final pkg in directDeps) {
      final importers = importersByPkg[pkg];
      if (importers == null || importers.isEmpty) continue;

      final pkgDir = pkgLocations[pkg];
      if (pkgDir == null) continue;

      final supported = _readPackageSupportedPlatforms(pkgDir);
      if (supported == null || supported.isEmpty) continue;

      final unsupported = enabled.difference(supported).toList()..sort();
      if (unsupported.isEmpty) continue;

      // Precision check: if every file importing the plugin guards platform
      // execution (e.g. `Platform.is*`, `kIsWeb`, `defaultTargetPlatform`,
      // `TargetPlatform`, or conditional import), stay silent.
      final unguardedImporters = [
        for (final f in importers)
          if (!_fileHasPlatformGuard(context, f, pkg)) f,
      ];
      if (unguardedImporters.isEmpty) continue;

      final evidence = <Evidence>[
        Evidence(
          'pubspec.yaml',
          context.findPubspecLine(pkg, underSection: 'dependencies'),
        ),
        for (final f in unguardedImporters.take(5))
          Evidence(f, _findPackageImportLine(context, f, pkg)),
      ];

      final supList = (supported.toList()..sort()).join(', ');
      final unsupList = unsupported.join(', ');
      findings.add(
        Finding(
          rule: id,
          severity: Severity.risk,
          title: '$pkg does not declare support for $unsupList',
          detail:
              'The project targets ${enabled.toList()..sort()} and imports $pkg '
              'without a platform guard, but the plugin only declares support for $supList.',
          evidence: dedupeEvidence(evidence),
          fix:
              'Guard calls to $pkg with a platform check or use a plugin that supports $unsupList.',
        ),
      );
    }

    return findings;
  }

  Set<String> _directNonDevDeps(RuleContext context) {
    final result = <String>{};
    if (context.packages.isNotEmpty) {
      for (final pkg in context.packages) {
        if (asBool(pkg['dev'])) continue;
        final name = asString(pkg['n']);
        if (name != null) result.add(name);
      }
      return result;
    }
    final deps = asMap(context.pubspecYaml?['dependencies']);
    if (deps != null) {
      for (final name in deps.keys) {
        if (name != 'flutter' && name != 'flutter_localizations') {
          result.add(name);
        }
      }
    }
    return result;
  }

  Set<String>? _readPackageSupportedPlatforms(String pkgDir) {
    final pubspecFile = File(p.join(pkgDir, 'pubspec.yaml'));
    if (!pubspecFile.existsSync()) return null;
    try {
      final doc = yamlToDart(loadYaml(pubspecFile.readAsStringSync()));
      final root = asMap(doc);
      if (root == null) return null;

      // Prefer Flutter plugin platform declarations.
      final pluginPlatforms = asMap(
        asMap(asMap(root['flutter'])?['plugin'])?['platforms'],
      );
      if (pluginPlatforms != null && pluginPlatforms.isNotEmpty) {
        return pluginPlatforms.keys.where(_knownPlatforms.contains).toSet();
      }

      // Fall back to explicit top-level `platforms:` section if present.
      final topPlatforms = asMap(root['platforms']);
      if (topPlatforms != null && topPlatforms.isNotEmpty) {
        return topPlatforms.keys.where(_knownPlatforms.contains).toSet();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  bool _projectChecksPlatform(RuleContext context) {
    for (final file in context.ir) {
      final path = asString(file['f']);
      if (path != null && _fileHasPlatformGuard(context, path, '')) return true;
    }
    return false;
  }

  bool _fileHasPlatformGuard(RuleContext context, String filePath, String pkg) {
    final irFile = context.irByFile[filePath];
    if (irFile != null) {
      for (final r in asMapList(irFile['refs'])) {
        final ref = asString(r['r']) ?? '';
        if (ref == 'kIsWeb' ||
            ref.startsWith('Platform.is') ||
            ref.startsWith('PlatformInfo.is') ||
            ref.startsWith('TargetPlatform.') ||
            ref == 'defaultTargetPlatform') {
          return true;
        }
      }
    }
    final src = context.readFile(filePath);
    if (src != null) {
      if (RegExp(
        r'\b(kIsWeb|defaultTargetPlatform|Platform\.is\w+|PlatformInfo\.is\w+|TargetPlatform\.\w+)\b',
      ).hasMatch(src)) {
        return true;
      }
      // Conditional import guarding the package.
      if (RegExp("import\\s+['\"][^'\"]+['\"]\\s+if\\s*\\(").hasMatch(src)) {
        return true;
      }
    }
    return false;
  }

  int _findPackageImportLine(RuleContext context, String filePath, String pkg) {
    final src = context.readFile(filePath);
    if (src == null) return 1;
    final lines = src.split('\n');
    final needle = 'package:$pkg/';
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].contains(needle)) return i + 1;
    }
    return 1;
  }
}
