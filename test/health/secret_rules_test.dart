import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/secret_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

List<Finding> _run(String source) => check(
  const HardcodedSecretKeyRule(),
  project(files: {'lib/a.dart': source}),
);

// Assembled at run time so secret scanners see no key in this repository.
const _random = 'q7RtZ2mWk9LpX4vBn8JcH3sFd6GyT1aEu5Ro';
final _stripe = ['sk', 'live', _random].join('_');
final _keys = <String, String>{
  'Stripe live secret key': _stripe,
  'AWS access key id': 'AK${'IA'}Q7RTZ2MWK9LPX4VB',
  'GitHub token': 'gh${'p_'}$_random',
  'Slack token': 'xox${'b-'}123987456012-${_random.substring(0, 20)}',
  'Slack webhook URL':
      'https://hooks.${'slack'}.com/services/T02QWMZ81/B07LKXP43/${_random.substring(0, 24)}',
  'private key': '-----BEGIN RSA ${'PRIVATE'} KEY-----\\n$_random$_random',
};

void main() {
  test('reports each format without repeating the value', () {
    for (final MapEntry(key: kind, value: secret) in _keys.entries) {
      final finding = _run("const k = '$secret';").single;
      expect(finding.title, contains(kind));
      final shown = '${finding.title} ${finding.detail} ${finding.fix}';
      expect(shown, isNot(contains(secret.substring(0, 5))));
      expect(places(finding), ['lib/a.dart:1']);
    }
  });

  test('joins adjacent literals and groups one kind per file', () {
    final half = _stripe.length ~/ 2;
    final finding = _run(
      "const a = '${_stripe.substring(0, half)}'\n  '${_stripe.substring(half)}';\n"
      "const b = '$_stripe';",
    ).single;
    expect(places(finding), ['lib/a.dart:1', 'lib/a.dart:3']);
  });

  test('ignores public keys, placeholders, headers and comments', () {
    for (final source in [
      "const k = 'AI${'za'}SyD4q7RtZ2mWk9LpX4vBn8JcH3sFd6GyT1a';",
      "const k = '${'sk_'
          'live_'}${'x' * 30}';",
      "const k = '${'AK'
          'IA'}IOSFODNN7EXAMPLE';",
      "final k = pem.replaceAll('-----BEGIN ${'PRIVATE'} KEY-----', '');",
      "const k = '${['sk', 'test', _random].join('_')}';",
      '// $_stripe\nconst k = 1;',
    ]) {
      expect(_run(source), isEmpty, reason: source);
    }
  });
}
