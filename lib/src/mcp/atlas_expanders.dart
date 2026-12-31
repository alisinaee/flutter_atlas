import 'safety.dart';

/// Reads a string field from [raw], returning `null` if missing or blank.
String? readString(Map<String, Object?> raw, String key) {
  final value = raw[key];
  if (value == null) return null;
  final str = sanitizeText(value.toString());
  return str.isEmpty ? null : str;
}

/// Reads an integer field from [raw].
int? readInt(Map<String, Object?> raw, String key) {
  final value = raw[key];
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

/// Reads a boolean from either a bool or `0`/`1` integer field in [raw].
bool? readBoolFlag(Map<String, Object?> raw, String key) {
  final value = raw[key];
  if (value is bool) return value;
  if (value is num) return value != 0;
  return null;
}

/// Reads a string list field from [raw].
List<String> readStringList(Map<String, Object?> raw, String key) {
  final value = raw[key];
  if (value is! List) return const <String>[];
  return <String>[
    for (final item in value)
      if (item != null) sanitizeText(item.toString()),
  ];
}

/// Reads a list of maps from [raw] under [key].
List<Map<String, Object?>> readMapList(Map<String, Object?> raw, String key) {
  final value = raw[key];
  if (value is! List) return const <Map<String, Object?>>[];
  return <Map<String, Object?>>[
    for (final item in value)
      if (item is Map) item.cast<String, Object?>(),
  ];
}

/// The label and reason of an item that a project override changed; empty for
/// what the scan found.
Map<String, Object?> expandSource(Map<String, Object?> raw) {
  final src = raw['src'];
  if (src is! Map) return const <String, Object?>{};
  final source = src.cast<String, Object?>();
  final reason = readString(source, 'reason');
  return <String, Object?>{
    'source': sanitizeText(
      'Project override · ${source['file']}:${source['line']}',
    ),
    if (reason != null) 'overrideReason': redactSecrets(reason),
  };
}

/// Expands a compact `screens` entry from `map['screens']`.
Map<String, Object?> expandScreen(Map<String, Object?> raw, {String? area}) {
  final id = readString(raw, 'id') ?? '';
  final file = readString(raw, 'f') ?? '';
  final line = readInt(raw, 'l');
  final rawWire = raw['wire'];
  final outline = <Map<String, Object?>>[];
  if (rawWire is List) {
    for (final entry in rawWire) {
      if (entry is List && entry.isNotEmpty) {
        outline.add(<String, Object?>{
          'kind': sanitizeText(entry[0]?.toString() ?? ''),
          if (entry.length > 1)
            'text': sanitizeText(entry[1]?.toString() ?? ''),
        });
      }
    }
  }
  final rawOverlays = readMapList(raw, 'ov');
  final overlays = <Map<String, Object?>>[
    for (final ov in rawOverlays)
      <String, Object?>{
        if (readString(ov, 'k') != null) 'kind': readString(ov, 'k'),
        if (readString(ov, 't') != null) 'target': readString(ov, 't'),
        if (readString(ov, 'txt') != null) 'text': readString(ov, 'txt'),
        'file': readString(ov, 'f') ?? file,
        'line': readInt(ov, 'l') ?? line,
      },
  ];

  return <String, Object?>{
    'id': id,
    if (readString(raw, 'route') != null) 'route': readString(raw, 'route'),
    if (readString(raw, 'kind') != null) 'kind': readString(raw, 'kind'),
    if (readString(raw, 'arg') != null) 'argumentType': readString(raw, 'arg'),
    'area': ?area,
    'file': file,
    'line': ?line,
    'description': ?readString(raw, 'description'),
    ...expandSource(raw),
    if (outline.isNotEmpty) 'widgetOutline': outline,
    if (readStringList(raw, 'parts').isNotEmpty)
      'widgets': readStringList(raw, 'parts'),
    if (readInt(raw, 'np') != null) 'partCount': readInt(raw, 'np'),
    if (readStringList(raw, 'logic').isNotEmpty)
      'stateHolders': readStringList(raw, 'logic'),
    if (readStringList(raw, 'api').isNotEmpty)
      'apiCalls': readStringList(raw, 'api'),
    if (readInt(raw, 'keys') != null) 'storageKeyCount': readInt(raw, 'keys'),
    if (readInt(raw, 'hard') != null)
      'hardcodedTextCount': readInt(raw, 'hard'),
    if (overlays.isNotEmpty) 'overlays': overlays,
  };
}

/// Expands a compact `edges` entry from `map['edges']`.
Map<String, Object?> expandEdge(Map<String, Object?> raw) {
  return <String, Object?>{
    'fromScreen': readString(raw, 'a') ?? '',
    'toScreen': readString(raw, 'b') ?? '',
    if (readString(raw, 'w') != null) 'widget': readString(raw, 'w'),
    if (readString(raw, 'how') != null)
      'navigationMethod': readString(raw, 'how'),
    if (readString(raw, 'arg') != null) 'argument': readString(raw, 'arg'),
    if (readString(raw, 'txt') != null) 'buttonText': readString(raw, 'txt'),
    if (readString(raw, 'on') != null) 'callback': readString(raw, 'on'),
    if (readString(raw, 'if') != null) 'condition': readString(raw, 'if'),
    'file': readString(raw, 'f') ?? '',
    if (readInt(raw, 'l') != null) 'line': readInt(raw, 'l'),
    ...expandCallers(raw),
    ...expandSource(raw),
  };
}

/// How many callers of a shared helper one link lists.
const int _maxCallers = 8;

/// The places that open a page through the shared helper [raw] is written in;
/// the count tells when there are more than are listed.
Map<String, Object?> expandCallers(Map<String, Object?> raw) {
  final callers = readMapList(raw, 'by');
  if (callers.isEmpty) return const <String, Object?>{};
  return <String, Object?>{
    'calledFrom': <Map<String, Object?>>[
      for (final use in callers.take(_maxCallers))
        <String, Object?>{
          if (readString(use, 'c') != null) 'widget': readString(use, 'c'),
          'file': readString(use, 'f') ?? '',
          if (readInt(use, 'l') != null) 'line': readInt(use, 'l'),
        },
    ],
    if (callers.length > _maxCallers) 'calledFromCount': callers.length,
  };
}

/// What starts the request [raw]: its `by`, with the control it is written in.
List<Map<String, Object?>> expandApiUses(Map<String, Object?> raw) => [
  for (final use in readMapList(raw, 'by'))
    <String, Object?>{
      'startedIn': readString(use, 'c') ?? '',
      if (readString(use, 'on') != null) 'callback': readString(use, 'on'),
      if (readString(use, 'txt') != null) 'label': readString(use, 'txt'),
      if (readString(use, 'if') != null) 'condition': readString(use, 'if'),
      'file': readString(use, 'f') ?? '',
      if (readInt(use, 'l') != null) 'line': readInt(use, 'l'),
    },
];

/// Expands a compact `logic` entry from `map['logic']`.
Map<String, Object?> expandStateHolder(
  Map<String, Object?> raw, {
  String? area,
}) {
  final name = readString(raw, 'n') ?? '';
  final file = readString(raw, 'f') ?? '';
  final line = readInt(raw, 'l');

  final methods = <Map<String, Object?>>[
    for (final m in readMapList(raw, 'm'))
      <String, Object?>{
        'name': readString(m, 'n') ?? '',
        'file': file,
        if (readInt(m, 'l') != null) 'line': readInt(m, 'l'),
        if (readStringList(m, 'emit').isNotEmpty)
          'emits': readStringList(m, 'emit'),
        if (readBoolFlag(m, 'notify') != null)
          'notifies': readBoolFlag(m, 'notify'),
      },
  ];

  final events = <Map<String, Object?>>[
    for (final ev in readMapList(raw, 'ev'))
      <String, Object?>{
        if (readString(ev, 'e') != null) 'event': readString(ev, 'e'),
        if (readString(ev, 'h') != null) 'handler': readString(ev, 'h'),
      },
  ];

  return <String, Object?>{
    'id': name,
    'name': name,
    if (readString(raw, 'k') != null) 'kind': readString(raw, 'k'),
    if (readString(raw, 'x') != null) 'superclass': readString(raw, 'x'),
    'area': ?area,
    'file': file,
    'line': ?line,
    if (methods.isNotEmpty) 'methods': methods,
    if (events.isNotEmpty) 'events': events,
    if (readStringList(raw, 'deps').isNotEmpty)
      'dependencies': readStringList(raw, 'deps'),
    if (readStringList(raw, 'states').isNotEmpty)
      'states': readStringList(raw, 'states'),
    if (readString(raw, 'prov') != null) 'provider': readString(raw, 'prov'),
  };
}

/// Expands a compact `api` entry from `map['api']`.
Map<String, Object?> expandApiCall(
  Map<String, Object?> raw, {
  required String id,
  String? area,
}) {
  final file = readString(raw, 'f') ?? '';
  final line = readInt(raw, 'l');
  return <String, Object?>{
    'id': id,
    if (readString(raw, 'v') != null) 'verb': readString(raw, 'v'),
    if (readString(raw, 'u') != null) 'url': readString(raw, 'u'),
    if (readString(raw, 'c') != null) 'className': readString(raw, 'c'),
    if (readString(raw, 'm') != null) 'method': readString(raw, 'm'),
    'area': ?area,
    'file': file,
    'line': ?line,
    'description': ?readString(raw, 'description'),
    ...expandSource(raw),
    if (readString(raw, 'ret') != null) 'returnType': readString(raw, 'ret'),
    if (readString(raw, 'req') != null) 'requestModel': readString(raw, 'req'),
    if (readString(raw, 'res') != null) 'responseModel': readString(raw, 'res'),
    if (raw['qp'] is Map && (raw['qp']! as Map).isNotEmpty)
      'queryParams': raw['qp'],
    if (raw['hdr'] is Map && (raw['hdr']! as Map).isNotEmpty)
      'headers': raw['hdr'],
    if (raw['mp'] is List && (raw['mp']! as List).isNotEmpty)
      'methodParams': raw['mp'],
    if (readStringList(raw, 'bk').isNotEmpty)
      'bodyKeys': readStringList(raw, 'bk'),
    if (readString(raw, 'b') != null) 'body': readString(raw, 'b'),
    if (readBoolFlag(raw, 'auth') != null)
      'requiresAuth': readBoolFlag(raw, 'auth'),
    if (readStringList(raw, 'st').isNotEmpty)
      'statuses': readStringList(raw, 'st'),
    if (readStringList(raw, 'thr').isNotEmpty)
      'throws': readStringList(raw, 'thr'),
  };
}

/// Expands a compact `store` entry from `map['store']`.
Map<String, Object?> expandStorageCall(
  Map<String, Object?> raw, {
  required String id,
  String? area,
}) {
  final file = readString(raw, 'f') ?? '';
  final line = readInt(raw, 'l');
  return <String, Object?>{
    'id': id,
    if (readString(raw, 'op') != null) 'operation': readString(raw, 'op'),
    if (readString(raw, 'on') != null) 'backend': readString(raw, 'on'),
    if (readString(raw, 'k') != null) 'key': readString(raw, 'k'),
    if (readString(raw, 'c') != null) 'className': readString(raw, 'c'),
    if (readString(raw, 'm') != null) 'method': readString(raw, 'm'),
    'area': ?area,
    'file': file,
    'line': ?line,
  };
}

/// Expands a compact `models` entry from `map['models']`.
Map<String, Object?> expandModel(Map<String, Object?> raw, {String? area}) {
  final name = readString(raw, 'n') ?? '';
  final file = readString(raw, 'f') ?? '';
  final line = readInt(raw, 'l');
  final jsonNames = _jsonNames(raw['jn']);
  final fields = <Map<String, Object?>>[];
  final rawFields = raw['fl'];
  if (rawFields is List) {
    for (final entry in rawFields) {
      if (entry is List && entry.isNotEmpty) {
        fields.add(<String, Object?>{
          'name': sanitizeText(entry[0]?.toString() ?? ''),
          if (entry.length > 1)
            'type': sanitizeText(entry[1]?.toString() ?? ''),
          ...?jsonNames[entry[0]?.toString()],
        });
      }
    }
  }
  return <String, Object?>{
    'id': name,
    'name': name,
    if (readString(raw, 'x') != null) 'superclass': readString(raw, 'x'),
    'area': ?area,
    'file': file,
    'line': ?line,
    if (fields.isNotEmpty) 'fields': fields,
  };
}

/// What `jn` says about each field, keyed by the Dart name. Fields it does not
/// list are absent.
Map<String?, Map<String, Object?>> _jsonNames(Object? jn) {
  if (jn is! List) return const <String?, Map<String, Object?>>{};
  return <String?, Map<String, Object?>>{
    for (final entry in jn)
      if (entry is List && entry.length > 1)
        entry[0]?.toString(): switch (entry[1]) {
          false => <String, Object?>{'inJson': false},
          final String name => <String, Object?>{
            'jsonName': sanitizeText(name),
          },
          _ => <String, Object?>{'jsonNameUnknown': true},
        },
  };
}

/// Expands a compact `ovl` entry from `map['ovl']`.
Map<String, Object?> expandOverlay(
  Map<String, Object?> raw, {
  required String id,
  String? area,
}) {
  final file = readString(raw, 'f') ?? '';
  final line = readInt(raw, 'l');
  return <String, Object?>{
    'id': id,
    if (readString(raw, 'k') != null) 'kind': readString(raw, 'k'),
    if (readString(raw, 'n') != null) 'name': readString(raw, 'n'),
    if (readString(raw, 'txt') != null) 'text': readString(raw, 'txt'),
    if (readString(raw, 'w') != null) 'widget': readString(raw, 'w'),
    'area': ?area,
    'file': file,
    'line': ?line,
  };
}

/// Expands a compact `pk` entry from `map['pk']`.
Map<String, Object?> expandPackage(
  Map<String, Object?> raw, {
  required String file,
  int? line,
}) {
  final name = readString(raw, 'n') ?? '';
  return <String, Object?>{
    'id': name,
    'name': name,
    if (readString(raw, 'v') != null) 'version': readString(raw, 'v'),
    if (readBoolFlag(raw, 'dev') != null) 'isDev': readBoolFlag(raw, 'dev'),
    if (readInt(raw, 'imp') != null) 'importCount': readInt(raw, 'imp'),
    if (readString(raw, 'cat') != null) 'category': readString(raw, 'cat'),
    'file': file,
    'line': ?line,
  };
}

/// Expands a compact `files` entry from `code['files']`.
Map<String, Object?> expandFileEntry(Map<String, Object?> raw) {
  final file = readString(raw, 'f') ?? '';
  return <String, Object?>{
    'id': file,
    'file': file,
    'line': 1,
    if (readString(raw, 'a') != null) 'area': readString(raw, 'a'),
    if (readString(raw, 'y') != null) 'layer': readString(raw, 'y'),
    if (readInt(raw, 'n') != null) 'lineCount': readInt(raw, 'n'),
    if (readInt(raw, 'x') != null) 'complexity': readInt(raw, 'x'),
    if (readInt(raw, 'ch') != null) 'changes': readInt(raw, 'ch'),
    if (readStringList(raw, 'cl').isNotEmpty)
      'classes': readStringList(raw, 'cl'),
    if (readString(raw, 's') != null) 'screenId': readString(raw, 's'),
    if (readStringList(raw, 'g').isNotEmpty)
      'stateHolders': readStringList(raw, 'g'),
    if (readInt(raw, 'p') != null) 'apiCallCount': readInt(raw, 'p'),
    if (readInt(raw, 'st') != null) 'storageCallCount': readInt(raw, 'st'),
    if (readBoolFlag(raw, 't') != null)
      'importedByTest': readBoolFlag(raw, 't'),
    if (readInt(raw, 'in') != null) 'importsInCount': readInt(raw, 'in'),
    if (readInt(raw, 'out') != null) 'importsOutCount': readInt(raw, 'out'),
  };
}

/// Expands a compact `cls` entry from `code['cls']`.
Map<String, Object?> expandClassEntry(
  Map<String, Object?> raw, {
  required String file,
}) {
  final fields = <Map<String, Object?>>[];
  final rawFields = raw['fl'];
  if (rawFields is List) {
    for (final entry in rawFields) {
      if (entry is List && entry.isNotEmpty) {
        fields.add(<String, Object?>{
          'name': sanitizeText(entry[0]?.toString() ?? ''),
          if (entry.length > 1)
            'type': sanitizeText(entry[1]?.toString() ?? ''),
        });
      }
    }
  }
  return <String, Object?>{
    'name': readString(raw, 'n') ?? '',
    if (readString(raw, 'x') != null) 'superclass': readString(raw, 'x'),
    if (readStringList(raw, 'i').isNotEmpty)
      'interfaces': readStringList(raw, 'i'),
    if (fields.isNotEmpty) 'fields': fields,
    if (readStringList(raw, 'm').isNotEmpty)
      'methods': readStringList(raw, 'm'),
    'file': file,
    if (readInt(raw, 'l') != null) 'line': readInt(raw, 'l'),
  };
}

/// Expands a recursive `trig` entry from `map['trig']`.
Map<String, Object?> expandTrigger(Map<String, Object?> raw) {
  final file = readString(raw, 'f') ?? '';
  final line = readInt(raw, 'l');
  final rawTrace = raw['tr'];
  return <String, Object?>{
    if (readString(raw, 'scr') != null) 'screen': readString(raw, 'scr'),
    if (readString(raw, 'w') != null) 'widget': readString(raw, 'w'),
    if (readString(raw, 'on') != null) 'callback': readString(raw, 'on'),
    if (readString(raw, 'txt') != null) 'label': readString(raw, 'txt'),
    if (readString(raw, 'if') != null) 'condition': readString(raw, 'if'),
    if (readString(raw, 'T') != null) 'stateHolder': readString(raw, 'T'),
    if (readString(raw, 'e') != null) 'event': readString(raw, 'e'),
    if (readString(raw, 'm') != null) 'method': readString(raw, 'm'),
    'file': file,
    'line': ?line,
    if (rawTrace is Map)
      'trace': expandTraceNode(rawTrace.cast<String, Object?>()),
  };
}

/// Recursively expands a trace node (`tr` / `ch`) from `map['trig']`.
Map<String, Object?> expandTraceNode(Map<String, Object?> raw) {
  final out = <String, Object?>{};
  if (readString(raw, 'c') != null) out['className'] = readString(raw, 'c');
  if (readString(raw, 'm') != null) out['method'] = readString(raw, 'm');
  if (readString(raw, 'logic') != null) {
    out['logicKind'] = readString(raw, 'logic');
  }
  if (readString(raw, 'emit') != null) {
    out['emitState'] = readString(raw, 'emit');
  }
  if (readString(raw, 'src') != null) out['source'] = readString(raw, 'src');
  if (readString(raw, 'throw') != null) {
    out['throws'] = readString(raw, 'throw');
  }
  if (readString(raw, 'catch') != null) {
    out['catches'] = readString(raw, 'catch');
  }
  if (readString(raw, 'if') != null) out['condition'] = readString(raw, 'if');
  if (readString(raw, 'on') != null) out['guard'] = readString(raw, 'on');
  if (readString(raw, 'f') != null) out['file'] = readString(raw, 'f');
  if (readInt(raw, 'l') != null) out['line'] = readInt(raw, 'l');

  final rawApi = raw['api'];
  if (rawApi is Map) {
    final apiMap = rawApi.cast<String, Object?>();
    final verb = readString(apiMap, 'v') ?? '';
    final url = readString(apiMap, 'u') ?? '';
    out['apiCall'] = expandApiCall(apiMap, id: '$verb $url'.trim());
  }
  final rawStore = raw['store'];
  if (rawStore is Map) {
    final storeMap = rawStore.cast<String, Object?>();
    final op = readString(storeMap, 'op') ?? '';
    final backend = readString(storeMap, 'on') ?? '';
    final key = readString(storeMap, 'k') ?? '';
    final file = readString(storeMap, 'f') ?? '';
    final line = readInt(storeMap, 'l') ?? 0;
    out['storageCall'] = expandStorageCall(
      storeMap,
      id: '$op $backend:$key ($file:$line)'.trim(),
    );
  }
  final children = readMapList(raw, 'ch');
  if (children.isNotEmpty) {
    out['steps'] = <Map<String, Object?>>[
      for (final child in children) expandTraceNode(child),
    ];
  }
  return out;
}

/// Expands a compact `unres` entry from `map['unres']`.
Map<String, Object?> expandUnresolved(Map<String, Object?> raw) {
  return <String, Object?>{
    if (readString(raw, 'w') != null) 'widget': readString(raw, 'w'),
    if (readString(raw, 'x') != null) 'sourceText': readString(raw, 'x'),
    if (readString(raw, 'k') != null) 'kind': readString(raw, 'k'),
    if (readString(raw, 'r') != null) 'reason': readString(raw, 'r'),
    'file': readString(raw, 'f') ?? '',
    if (readInt(raw, 'l') != null) 'line': readInt(raw, 'l'),
  };
}
