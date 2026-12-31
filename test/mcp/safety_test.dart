import 'package:flutter_atlas/src/mcp/safety.dart';
import 'package:test/test.dart';

const String _secret = 'q8Zr71LmPw92XcVb';

void main() {
  test('redacts a value whatever comes before the secret word', () {
    for (final line in [
      "const apiKey = '$_secret';",
      "static const _apiKey = '$_secret';",
      "const kStripeSecretKey = '$_secret';",
      "const userPassword = '$_secret';",
      "const apiKeyProd = '$_secret';",
      "final h = {'api_key': '$_secret', 'x-api-key': '$_secret'};",
      "h['api_key'] = '$_secret';",
      "String get apiKey => '$_secret';",
      "apiKey ??= r'$_secret';",
      "if (password == '$_secret') return;",
      'const _password = "it\'s$_secret";',
      "const _password = 'it\\'s$_secret';",
      "const apiKey = '''$_secret''';",
      'const apiKey = r"""$_secret""";',
      "const apiKey = '''\n$_secret\n''';",
      "const apiKey = 'q8Zr71Lm'\n    '$_secret';",
    ]) {
      expect(redactSecrets(line), isNot(contains(_secret)), reason: line);
      expect(redactSecrets(line), contains('[REDACTED]'), reason: line);
    }
  });

  test('keeps routes and names that only mention a secret', () {
    for (final line in [
      "static const resetPassword = '/auth/reset-password';",
      "const passwordLabel = 'Your password';",
      "final apiKey = env.read('KEY_NAME');",
      "const title = 'Password';",
      "final body = {'password': '', 'name': 'Someone'};",
      "password: 'ab',",
    ]) {
      expect(redactSecrets(line), line);
    }
  });

  test('redacts across lines and keeps the line numbers', () {
    final lines = [
      'const _apiKey =',
      "    '$_secret';",
      "const pem = '''-----BEGIN PRIVATE KEY-----",
      _secret,
      "-----END PRIVATE KEY-----''';",
      '// Bearer',
      '// next',
      'class Last {}',
    ];
    final redacted = redactSecretLines(lines);
    expect(redacted, hasLength(lines.length));
    expect(redacted.join('\n'), isNot(contains(_secret)));
    expect(redacted.sublist(5), lines.sublist(5));
    expect(redactSecretLines(const []), isEmpty);
  });
}
