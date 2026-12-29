/// Small shared string, list, sorting, and file helpers for the map stage.
library;

import 'dart:io';

/// Returns [value] if non-null and non-empty, otherwise null (matches Python
/// truthiness fallback for strings).
String? nonEmpty(String? value) =>
    (value == null || value.isEmpty) ? null : value;

/// Safe prefix of [value] up to [maxLength] characters.
String takePrefix(String value, int maxLength) {
  if (value.length <= maxLength) return value;
  return value.substring(0, maxLength);
}

/// Safe prefix of [items] up to [maxCount] elements.
List<T> takeList<T>(List<T> items, int maxCount) {
  if (items.length <= maxCount) return List<T>.of(items);
  return items.sublist(0, maxCount);
}

/// Stable sort preserving original order on equal elements (matching Python's
/// Timsort).
List<T> stableSort<T>(List<T> items, int Function(T a, T b) compare) {
  final indexed = <(int, T)>[
    for (var i = 0; i < items.length; i++) (i, items[i]),
  ];
  indexed.sort((a, b) {
    final cmp = compare(a.$2, b.$2);
    return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
  });
  return [for (final pair in indexed) pair.$2];
}

/// Strips private-name disambiguation suffixes (e.g. `_Foo__lib_a_b` -> `_Foo`)
/// from [value].
String stripPrivateSuffix(String value) {
  return value.replaceAllMapped(_privateSuffixPattern, (m) => m.group(1)!);
}

/// Reads [file] as UTF-8, falling back to raw byte code-units on invalid UTF-8.
String readFileLossy(File file) {
  if (!file.existsSync()) return '';
  try {
    return file.readAsStringSync();
  } catch (_) {
    return String.fromCharCodes(file.readAsBytesSync());
  }
}

final RegExp _privateSuffixPattern = RegExp(r'\b(_\w+?)__lib_\w+');
