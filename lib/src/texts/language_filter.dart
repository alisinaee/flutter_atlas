/// Narrows the translations in a report to chosen languages. The saved map
/// keeps every language; only what a page shows is filtered.
library;

/// Requested language codes resolved against the ones a project has.
class LanguageSelection {
  const LanguageSelection({
    required this.kept,
    required this.omitted,
    required this.unknown,
  });

  /// Matches [requested] against [available], ignoring case and treating `_`
  /// like `-`. A code without a region, such as `pt`, also picks up `pt_BR`
  /// when there is no plain `pt`.
  factory LanguageSelection.of(List<String> available, List<String> requested) {
    String normal(String code) => code.toLowerCase().replaceAll('_', '-');
    final kept = <String>{};
    final unknown = <String>[];
    for (final request in requested.map(normal)) {
      var found = available.where((code) => normal(code) == request);
      if (found.isEmpty) {
        found = available.where((c) => normal(c).startsWith('$request-'));
      }
      if (found.isEmpty) unknown.add(request);
      kept.addAll(found);
    }
    return LanguageSelection(
      kept: [...available.where(kept.contains)],
      omitted: [...available.where((code) => !kept.contains(code))],
      unknown: unknown,
    );
  }

  final List<String> kept;
  final List<String> omitted;

  /// Requested codes that match no language of the project.
  final List<String> unknown;
}

/// Every language code of a project, from the `texts` of its [code] map and
/// the translation summary of its [map].
List<String> availableLanguages(
  Map<String, Object?> map,
  Map<String, Object?> code,
) => {
  for (final language in _list(_object(code['texts'])['langs'])) '$language',
  for (final entry in _list(_object(map['i18n'])['langs']))
    '${_object(entry)['c']}',
}.toList();

/// Copies of [map] and [code] that hold only [languages]. When any language is
/// left out, `code.texts.omitted` lists those codes. The inputs are unchanged.
({Map<String, Object?> map, Map<String, Object?> code}) filterLanguages({
  required Map<String, Object?> map,
  required Map<String, Object?> code,
  required List<String> languages,
}) {
  final selection = LanguageSelection.of(
    availableLanguages(map, code),
    languages,
  );
  if (selection.omitted.isEmpty) return (map: map, code: code);
  final kept = selection.kept.toSet();
  return (
    map: {
      ...map,
      if (map['i18n'] != null) 'i18n': _summary(_object(map['i18n']), kept),
    },
    code: {
      ...code,
      'texts': _texts(_object(code['texts']), kept, selection.omitted),
    },
  );
}

Map<String, Object?> _texts(
  Map<String, Object?> texts,
  Set<String> kept,
  List<String> omitted,
) => {
  ...texts,
  'langs': [..._list(texts['langs']).where(kept.contains)],
  'keys': [for (final key in _list(texts['keys'])) _values(key, kept)],
  'omitted': omitted,
};

/// The map's translation summary. Counts of the kept languages are unchanged.
Map<String, Object?> _summary(Map<String, Object?> i18n, Set<String> kept) => {
  ...i18n,
  'langs': [
    ..._list(i18n['langs']).where((l) => kept.contains(_object(l)['c'])),
  ],
  if (i18n['sample'] != null)
    'sample': [for (final s in _list(i18n['sample'])) _values(s, kept)],
  if (i18n['rtl'] != null) 'rtl': [..._list(i18n['rtl']).where(kept.contains)],
};

/// An entry whose `v` maps languages to translations.
Map<String, Object?> _values(Object? entry, Set<String> kept) {
  final values = _object(_object(entry)['v']);
  return {
    ..._object(entry),
    'v': {
      for (final MapEntry(:key, :value) in values.entries)
        if (kept.contains(key)) key: value,
    },
  };
}

Map<String, Object?> _object(Object? value) =>
    value is Map ? value.cast<String, Object?>() : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];
