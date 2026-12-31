/// Serializes typed map-stage models to the `<app>.map.json` output schema,
/// stripping empty/null values (`slim`) and private-symbol disambiguation
/// suffixes.
library;

import 'dart:convert';

import 'api_calls.dart';
import 'api_uses.dart';
import 'coverage.dart';
import 'findings.dart';
import 'ir_types.dart';
import 'map_data.dart';
import 'models.dart';
import 'overlays.dart';
import 'packages.dart';
import 'platforms.dart';
import 'screens_nav.dart';
import 'state_holders.dart';
import 'storage.dart';
import 'translations.dart';

export 'map_data.dart';

/// Converts [data] into the slimmed JSON map matching `<app>.map.json`.
Map<String, Object?> serializeProjectMap(ProjectMapData data) {
  final raw = <String, Object?>{
    'name': data.name,
    'repo': data.repo,
    'desc': data.description,
    'commit': data.commit,
    'date': data.date,
    'lines': data.lines,
    'nfiles': data.fileCount,
    'nclass': data.classCount,
    'nwidget': data.widgetCount,
    'ntest': data.testCount,
    'screens': [for (final s in data.screens) _serializeScreen(s)],
    'edges': [for (final e in data.edges) _serializeEdge(e)],
    'unres': [for (final u in data.unresolved) _serializeUnresolved(u)],
    'overlays': data.overlayCount,
    'ovl': [for (final o in data.overlays) _serializeOverlay(o)],
    'logic': [for (final l in data.logicHolders) _serializeLogic(l)],
    'kinds': data.logicKindCounts,
    'prov': data.providerKindCounts,
    'trig': [for (final t in data.selectedTriggers) _serializeTrigger(t)],
    'ntrig': data.totalTriggerCount,
    'rx': {
      for (final entry in data.reactions.entries)
        entry.key: [
          for (final r in entry.value)
            {'w': r.widget, 'x': r.action, 'l': r.line, 'f': r.file},
        ],
    },
    'react': data.observerCount,
    'api': [
      for (final a in data.apiCalls)
        _serializeApi(a, data.apiUses[a] ?? const []),
    ],
    'store': [for (final s in data.storageOps) _serializeStorage(s)],
    'models': [for (final m in takeList(data.models, 250)) _serializeModel(m)],
    'nmodel': data.totalModelCount,
    'i18n': data.i18n != null ? _serializeI18n(data.i18n!) : null,
    'hard': [for (final h in data.hardcodedTexts) _serializeHardcoded(h)],
    'nhard': data.hardcodedTexts.length,
    'has': data.platforms.hasPlatform,
    'plat': _serializePlatforms(data.platforms),
    'pb': [
      for (final b in takeList(data.platforms.allBranches, 60))
        {
          'r': b.ref,
          'f': b.file,
          'l': b.line,
          'c': b.ownerClass,
          's': b.sourceLine,
        },
    ],
    'npb': data.platforms.allBranches.length,
    'pbc': data.platforms.branchCounts,
    'pk': [for (final pkg in data.packages) _serializePackage(pkg)],
    'find': [for (final f in data.findings) _serializeFinding(f)],
    'cov': _serializeCoverage(data.coverage),
  };

  final slimmed = _cleanAndSlim(raw) as Map<String, Object?>;

  if (data.selfNavs.isNotEmpty) {
    slimmed['selfl'] = [
      for (final s in data.selfNavs)
        {
          'a': stripPrivateSuffix(s.screen),
          'b': stripPrivateSuffix(s.screen),
          'f': s.file,
          'l': s.line,
          if (s.by.isNotEmpty) 'by': _serializeUses(s.by),
        },
    ];
  }
  if (data.externalNavs.isNotEmpty) {
    slimmed['ext'] = [
      for (final e in data.externalNavs)
        {
          'b': stripPrivateSuffix(e.toScreen),
          'f': e.file,
          'l': e.line,
          if (e.condition != null) 'if': e.condition,
          if (e.by.isNotEmpty) 'by': _serializeUses(e.by),
        },
    ];
  }
  slimmed['selfnav'] = data.selfNavs.length;
  if (data.hubs.isNotEmpty) {
    slimmed['hubs'] = [
      for (final hub in data.hubs)
        {
          'n': hub.name,
          'f': hub.file,
          'l': hub.line,
          'on': hub.on,
          'opens': [
            for (final open in hub.opens)
              {
                'b': stripPrivateSuffix(open.screen),
                'case': open.value,
                'f': open.file,
                'l': open.line,
              },
          ],
          'from': [for (final s in hub.from) stripPrivateSuffix(s)],
          'fromAt': [
            for (final s in hub.fromAt)
              {'a': stripPrivateSuffix(s.screen), 'f': s.file, 'l': s.line},
          ],
        },
    ];
  }
  if (data.adapterUsage.isNotEmpty) {
    slimmed['adp'] = [
      for (final use in data.adapterUsage)
        {'k': use.category, 'call': use.call, 'n': use.count},
    ];
  }

  return slimmed;
}

/// Serializes a [TraceCallNode] to raw (unslimmed) map form — also used for
/// Python-compatible trace length ranking.
Map<String, Object?> serializeTraceNodeRaw(TraceCallNode node) {
  final map = <String, Object?>{
    'c': node.className,
    'm': node.methodName,
    'f': node.file,
    'l': node.line,
    'ch': [for (final step in node.children) _serializeTraceStepRaw(step)],
  };
  if (node.logicKind != null) {
    map['logic'] = node.logicKind;
  }
  if (node.condition != null) {
    map['if'] = node.condition;
  }
  return map;
}

/// Computes the exact character length of Python's default `json.dumps(value)`
/// (`separators=(', ', ': ')`, ASCII-escaped non-ASCII) for trigger ranking.
int pythonJsonDumpsLength(Object? value) {
  if (value == null) return 4; // null
  if (value is bool) return value ? 4 : 5;
  if (value is num) return value.toString().length;
  if (value is String) {
    final encoded = jsonEncode(value);
    var extra = 0;
    for (final rune in value.runes) {
      if (rune > 0x7F) {
        // Python json.dumps escapes non-ASCII as \uXXXX (6 chars vs 1 char).
        extra += rune > 0xFFFF ? 11 : 5;
      }
    }
    return encoded.length + extra;
  }
  if (value is List<Object?>) {
    if (value.isEmpty) return 2;
    var len = 2 + (value.length - 1) * 2;
    for (final item in value) {
      len += pythonJsonDumpsLength(item);
    }
    return len;
  }
  if (value is Map<Object?, Object?>) {
    if (value.isEmpty) return 2;
    var len = 2 + (value.length - 1) * 2;
    for (final entry in value.entries) {
      len += pythonJsonDumpsLength(entry.key.toString());
      len += 2; // ': '
      len += pythonJsonDumpsLength(entry.value);
    }
    return len;
  }
  return 0;
}

Map<String, Object?> _serializeTraceStepRaw(TraceStep step) {
  return switch (step) {
    TraceEmitStep s => {
      'emit': s.emit,
      'l': s.line,
      'on': s.condition,
      if (s.source != null) 'src': s.source,
    },
    TraceCatchStep s => {'catch': s.caught, 'l': s.line},
    TraceThrowStep s => {'throw': s.thrown, 'l': s.line, 'if': s.condition},
    TraceApiStep s => {'api': _serializeApiRaw(s.api)},
    TraceStoreStep s => {'store': _serializeStorage(s.storage)},
    TraceCallNode n => serializeTraceNodeRaw(n),
  };
}

Map<String, Object?> _serializeScreen(ScreenSummary s) => {
  'id': s.id,
  'route': s.route,
  'kind': s.kind,
  'arg': s.argumentType,
  'f': s.file,
  'l': s.line,
  'wire': [
    for (final w in s.wireframe) [w.kind, w.text],
  ],
  'parts': s.parts,
  'np': s.partCount,
  'logic': s.logic,
  'api': s.apis,
  'keys': s.keyCount,
  'k10': s.sampleKeys,
  'hard': s.hardcodedCount,
  if (s.steps != null)
    'steps': [
      for (final step in s.steps!.steps)
        {
          'n': stripPrivateSuffix(step.widget),
          'i': step.index,
          'f': step.file,
          'l': step.line,
        },
    ],
  if (s.steps != null)
    'stepEdges': [
      for (final e in s.steps!.edges)
        {
          'from': e.from,
          'to': e.to,
          'm': e.method,
          'f': e.file,
          'l': e.line,
          'if': e.condition,
        },
    ],
  'msg': [
    for (final m in s.messages) {'t': m.text, 'f': m.file, 'l': m.line},
  ],
  'ov': [
    for (final o in s.overlays)
      {
        'k': o.kind,
        't': o.targetWidget,
        'l': o.line,
        'f': o.file,
        'txt': o.label,
      },
  ],
};

Map<String, Object?> _serializeEdge(NavEdge e) => {
  'a': e.fromScreen,
  'b': e.toScreen,
  'w': e.widget,
  'l': e.line,
  'f': e.file,
  'how': e.how,
  'arg': e.argument,
  'txt': e.label,
  'on': e.callbackOn,
  'if': e.condition,
  'via': e.via,
  if (e.by.isNotEmpty) 'by': _serializeUses(e.by),
};

/// The callers of the helper a link is written in.
List<Map<String, Object?>> _serializeUses(List<NavUse> uses) => [
  for (final use in uses)
    {'f': use.file, 'l': use.line, 'c': stripPrivateSuffix(use.cls)},
];

Map<String, Object?> _serializeUnresolved(UnresolvedNav u) => {
  'w': u.widget,
  'l': u.line,
  'f': u.file,
  'x': u.expression,
};

Map<String, Object?> _serializeOverlay(OverlayCall o) => {
  'k': o.kind,
  'n': o.name,
  'txt': o.text,
  'w': o.widget,
  'f': o.file,
  'l': o.line,
  if (o.by.isNotEmpty)
    'by': [
      for (final use in o.by)
        {'f': use.file, 'l': use.line, 'c': use.cls, 'txt': use.text},
    ],
};

Map<String, Object?> _serializeLogic(LogicHolder l) => {
  'n': l.name,
  'k': l.kind,
  'x': l.extendsOrFields,
  'f': l.file,
  'l': l.line,
  'm': [
    for (final m in l.methods)
      {'n': m.name, 'l': m.line, 'emit': m.emits, 'notify': m.notifyCount},
  ],
  'ev': [
    for (final e in l.events) {'e': e.event, 'h': e.handler},
  ],
  'deps': l.dependencies,
  'states': l.states,
  if (l.providerName != null) 'prov': l.providerName,
};

Map<String, Object?> _serializeTrigger(UiTrigger t) => {
  'w': t.widget,
  'on': t.callbackOn,
  'l': t.line,
  'f': t.file,
  'T': t.targetLogic,
  'e': t.event,
  'm': t.method,
  'if': t.condition,
  'txt': t.label,
  'tr': t.trace != null ? serializeTraceNodeRaw(t.trace!) : null,
  'scr': t.screen,
};

Map<String, Object?> _serializeApiRaw(ApiCall a) => {
  'v': a.verb,
  'u': a.url,
  'c': a.className,
  'm': a.methodName,
  'f': a.file,
  'l': a.line,
  'ret': a.returnType,
  'req': a.requestType,
  'res': a.responseType,
  'qp': a.queryParams,
  'hdr': a.headers,
  'mp': [
    for (final p in a.methodParams) [p.$1, p.$2],
  ],
  'bk': a.bodyKeys,
  'b': a.bodySnippet,
  'auth': a.hasAuthHeader,
  'st': a.statusChecks,
  'thr': a.throws,
  'par': a.params,
};

Map<String, Object?> _serializeApi(ApiCall a, List<ApiUse> uses) => {
  ..._serializeApiRaw(a),
  if (uses.isNotEmpty)
    'by': [
      for (final use in uses)
        {
          'f': use.file,
          'l': use.line,
          'c': stripPrivateSuffix(use.cls),
          'on': ?use.on,
          'txt': ?use.text,
          'if': ?use.condition,
        },
    ],
};

Map<String, Object?> _serializeStorage(StorageOp s) => {
  'op': s.operation,
  'on': s.target,
  'k': s.key,
  'c': s.className,
  'm': s.methodName,
  'f': s.file,
  'l': s.line,
  if (s.by.isNotEmpty)
    'by': [
      for (final use in s.by)
        {'f': use.file, 'l': use.line, 'c': use.cls, 'm': use.method},
    ],
};

Map<String, Object?> _serializeModel(DataModel m) => {
  'n': m.name,
  'x': m.superclass,
  'f': m.file,
  'l': m.line,
  'fl': [
    for (final pair in m.fields) [pair.$1, pair.$2],
  ],
  // Dropped when empty, so only models with other JSON names carry it.
  'jn': [
    for (final j in m.jsonNames) [j.field, j.excluded ? false : j.name],
  ],
};

Map<String, Object?> _serializeI18n(I18nSummary i18n) => {
  'total': i18n.totalKeys,
  'langs': [
    for (final lang in i18n.languages)
      {'c': lang.code, 'n': lang.translatedCount, 'same': lang.sameAsBaseCount},
  ],
  'unused': i18n.unusedCount,
  'ux': i18n.unusedSample,
  'sample': [
    for (final s in i18n.samples) {'k': s.key, 'v': s.values},
  ],
  'rtl': i18n.rtlLocales,
};

Map<String, Object?> _serializeHardcoded(HardcodedText h) => {
  's': h.text,
  'c': h.owner,
  'f': h.file,
  'l': h.line,
};

Map<String, Object?> _serializePlatforms(PlatformAnalysis plat) {
  final result = <String, Object?>{
    'android': {
      'name': plat.android.name,
      'id': plat.android.applicationId,
      'min': plat.android.minSdk,
      'perm': plat.android.permissions,
      'dbg': plat.android.debugPermissions,
      'links': plat.android.links,
      'comp': plat.android.components,
    },
    'ios': {
      'name': plat.ios.name,
      'id': plat.ios.bundleId,
      'min': plat.ios.minVersion,
      'perm': [
        for (final perm in plat.ios.permissions)
          {'k': perm.key, 'v': perm.description},
      ],
      'links': plat.ios.links,
      'bg': plat.ios.backgroundModes,
      'ent': plat.ios.entitlements,
      'ext': plat.ios.extensions,
    },
  };
  if (plat.macos != null) {
    result['macos'] = {
      'ent': plat.macos!.entitlements,
      'min': plat.macos!.minVersion,
    };
  }
  return result;
}

Map<String, Object?> _serializePackage(PackageEntry pkg) => {
  'n': pkg.name,
  'v': pkg.version,
  'dev': pkg.isDev ? 1 : 0,
  'imp': pkg.importCount,
  'cat': pkg.category,
};

Map<String, Object?> _serializeFinding(MapFinding f) => {
  'sev': f.severity,
  't': f.title,
  'd': f.detail,
  'f': f.file,
  'l': f.line,
  'rule': f.rule,
};

Map<String, Object?> _serializeCoverage(CoverageStats c) => {
  'callbacks': c.callbacks,
  'files': [c.filesTotal, c.filesParsed],
  'routes': [c.routesTotal, c.routesResolved],
  'api': [c.apiTotal, c.apiWithUrl],
  'trig': [c.triggersTotal, c.triggersTraced],
};

Object? _cleanAndSlim(Object? value) {
  if (value is String) {
    return stripPrivateSuffix(value);
  }
  if (value is List<Object?>) {
    return [for (final item in value) _cleanAndSlim(item)];
  }
  if (value is Map<Object?, Object?>) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      final key = entry.key.toString();
      if (key == 'par' || key == '_m') continue;
      final val = entry.value;
      if (_isEmptyForSlim(val)) continue;
      result[stripPrivateSuffix(key)] = _cleanAndSlim(val);
    }
    return result;
  }
  return value;
}

bool _isEmptyForSlim(Object? value) {
  if (value == null) return true;
  if (value is String) return value.isEmpty;
  if (value is List) return value.isEmpty;
  if (value is Map) return value.isEmpty;
  return false;
}
