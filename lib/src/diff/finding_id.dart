import '../atlas.dart';

/// Rules whose title is a running total, so the file alone names the problem.
const Set<String> _totalsRules = {
  'import-loop',
  'layer-direction',
  'complex-and-often-changed',
  'hotspot-without-test',
  'screen-without-entry',
  'translations-incomplete',
  'empty-handler',
};

/// How often each finding identity occurs in [finding].
///
/// An identity is rule, file and a stable subject, never a line number, so it
/// survives edits that move code. The number is how many places in that file
/// are affected, which lets a new place in a known file be noticed.
Map<String, int> findingIds(Finding finding) {
  final places = <String, Set<int>>{};
  for (final evidence in finding.evidence) {
    places.putIfAbsent(evidence.file, () => {}).add(evidence.line);
  }
  final ids = <String, int>{};
  for (final subject in _subjects(finding)) {
    for (final MapEntry(key: file, value: lines) in places.entries) {
      ids['${finding.rule}|$file|$subject'] = lines.length;
    }
  }
  return ids;
}

/// Sums [findingIds] over [findings].
Map<String, int> countFindingIds(Iterable<Finding> findings) {
  final total = <String, int>{};
  for (final finding in findings) {
    for (final MapEntry(key: id, value: count) in findingIds(finding).entries) {
      total[id] = (total[id] ?? 0) + count;
    }
  }
  return total;
}

List<String> _subjects(Finding finding) {
  if (_totalsRules.contains(finding.rule)) return const [''];
  switch (finding.rule) {
    case 'controller-not-disposed':
    case 'stream-subscription-not-cancelled':
      return [finding.title.split(' ').first];
    case 'unused-package':
      // "a, b are listed under dependencies ...": one identity per package.
      return finding.detail
          .split(RegExp(' (?:is|are) listed '))
          .first
          .split(', ');
    // `denied-import` too: its title is "<from> must not import <to>", so the id
    // names the entry and the importing file.
    default:
      return [finding.title];
  }
}
