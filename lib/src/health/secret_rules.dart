import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';

/// Reports secret keys written into the source, for formats that can only be
/// secrets. The value is never repeated: only its first four characters.
///
/// Firebase and Google `AIza…` keys are public by design and are not matched.
class HardcodedSecretKeyRule extends Rule {
  const HardcodedSecretKeyRule();

  @override
  String get id => 'hardcoded-secret-key';

  @override
  String get summary =>
      'A secret key or private key is hardcoded in the source and ships inside the app.';

  @override
  Iterable<Finding> run(RuleContext context) sync* {
    for (final file in context.ir) {
      final path = asString(file['f']) ?? '';
      final parsed = context.parseFile(path);
      if (parsed == null) continue;
      final strings = _Strings();
      parsed.unit.accept(strings);
      // One finding per kind of secret in a file.
      final places = <(String, String), List<Evidence>>{};
      for (final (offset, value) in strings.found) {
        for (final format in _formats) {
          for (final match in format.pattern.allMatches(value)) {
            if (_isPlaceholder(match.group(1)!)) continue;
            final shown = match.group(0)!.substring(0, 4);
            (places[(format.kind, shown)] ??= []).add(
              Evidence(path, parsed.lineInfo.getLocation(offset).lineNumber),
            );
          }
        }
      }
      for (final MapEntry(key: (kind, shown), value: evidence)
          in places.entries) {
        yield Finding(
          rule: id,
          severity: Severity.risk,
          title: 'A $kind ($shown…) is hardcoded',
          detail:
              'The source holds a $kind starting with "$shown". Anyone with the '
              'app or the repository can extract it and use it.',
          evidence: dedupeEvidence(evidence),
          fix:
              'Revoke this key, then keep the new one on a server and call that from the app.',
        );
      }
    }
  }
}

/// A recognisable secret. Group 1 is the random part.
class _SecretFormat {
  const _SecretFormat(this.kind, this.pattern);

  final String kind;
  final RegExp pattern;
}

final List<_SecretFormat> _formats = [
  _SecretFormat(
    'Stripe live secret key',
    RegExp(r'\b[sr]k_live_([0-9A-Za-z]{20,})'),
  ),
  _SecretFormat('AWS access key id', RegExp(r'\bAKIA([0-9A-Z]{16})\b')),
  _SecretFormat('GitHub token', RegExp(r'\bgh[pousr]_([0-9A-Za-z]{36})\b')),
  _SecretFormat('GitHub token', RegExp(r'\bgithub_pat_([0-9A-Za-z_]{60,})')),
  _SecretFormat(
    'Slack token',
    RegExp(r'\bxox[baprs]-(\d{8,}-[0-9A-Za-z-]{12,})'),
  ),
  _SecretFormat(
    'Slack webhook URL',
    RegExp(
      r'https://hooks\.slack\.com/services/(T[A-Z0-9]{7,}/B[A-Z0-9]{7,}/[0-9A-Za-z]{20,})',
    ),
  ),
  // The header alone is what key-handling code looks for; require a body.
  _SecretFormat(
    'private key',
    RegExp(
      r'-----BEGIN (?:[A-Z]+ )?PRIVATE KEY-----(?:\s|\\n)*([0-9A-Za-z+/=]{40,})',
    ),
  ),
];

bool _isPlaceholder(String body) =>
    RegExp(
      r'example|placeholder|your|dummy|fake|sample|xxxx|\*\*\*|000000|abcdefgh',
      caseSensitive: false,
    ).hasMatch(body) ||
    body.split('').toSet().length < 8;

/// String literal values with their offsets. Adjacent literals are one value.
class _Strings extends RecursiveAstVisitor<void> {
  final List<(int, String)> found = [];

  @override
  void visitAdjacentStrings(AdjacentStrings node) {
    final value = node.stringValue;
    if (value == null) {
      super.visitAdjacentStrings(node);
    } else {
      found.add((node.offset, value));
    }
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) =>
      found.add((node.offset, node.value));

  @override
  void visitInterpolationString(InterpolationString node) =>
      found.add((node.offset, node.value));
}
