import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'storage_key_uses.dart';

/// Reports local storage keys that are read by the app but never written.
class StorageKeyReadNeverWrittenRule extends Rule {
  const StorageKeyReadNeverWrittenRule();

  @override
  String get id => 'storage-key-read-never-written';

  @override
  String get summary =>
      'A device storage key is read from local storage, but nothing in the app ever writes it.';

  static const Set<String> _readOps = {
    'getString',
    'getInt',
    'getBool',
    'getDouble',
    'getStringList',
    'get',
    'read',
    'containsKey',
  };

  static const Set<String> _writeOps = {
    'setString',
    'setInt',
    'setBool',
    'setDouble',
    'setStringList',
    'set',
    'write',
    'put',
    'putAll',
    'insert',
    'update',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    if (context.storeOps.isEmpty) return const [];

    final readsByKey = <String, List<Evidence>>{};
    final writtenKeys = <String>{};
    var hasDynamicWrite = false;

    for (final op in context.storeOps) {
      final method = asString(op['op']) ?? '';
      final rawKey = asString(op['k'])?.trim() ?? '';
      final file = asString(op['f']);
      final line = asInt(op['l']) ?? 1;
      if (file == null || file.isEmpty) continue;

      final isRead = _readOps.contains(method);
      final isWrite = _writeOps.contains(method);
      if (!isRead && !isWrite) continue;

      final resolvedKey = _resolveStorageKey(context, op, rawKey);
      if (resolvedKey == null) {
        if (isWrite) hasDynamicWrite = true;
        continue;
      }

      if (isWrite) {
        writtenKeys.add(resolvedKey);
      } else if (isRead) {
        (readsByKey[resolvedKey] ??= []).add(Evidence(file, line));
      }
    }

    // Also scan IR operations for any write call that mentions a candidate key
    // directly (in case a wrapper wasn't captured in `map['store']`).
    final candidateKeys = readsByKey.keys
        .where((k) => !writtenKeys.contains(k))
        .toSet();
    if (candidateKeys.isEmpty) return const [];

    final dynamicallyUsedKeys = _findKeysWrittenOrPassedElsewhere(
      context,
      candidateKeys,
      hasDynamicWrite: hasDynamicWrite,
    );

    final usedOtherwise = keysUsedBeyondReads(context, candidateKeys);

    final findings = <Finding>[];
    for (final key in candidateKeys) {
      if (dynamicallyUsedKeys.contains(key) || usedOtherwise.contains(key)) {
        continue;
      }
      final evidence = dedupeEvidence(readsByKey[key]!);
      findings.add(
        Finding(
          rule: id,
          severity: Severity.risk,
          title: 'Storage key "$key" is read but never written',
          detail:
              'Code reads "$key" from local storage, but no write to "$key" '
              'was found anywhere in the app, so the read will always return null or its default.',
          evidence: evidence,
          fix:
              'Write "$key" where it should be saved, or fix a mismatch between the read and write key names.',
        ),
      );
    }
    return findings;
  }

  static final RegExp _collection = RegExp('^(isar|objectbox):');

  /// Resolves a storage key only when it is a concrete literal or constant.
  /// Returns `null` for dynamic variables, expressions, or `(all)`.
  String? _resolveStorageKey(
    RuleContext context,
    Map<String, Object?> op,
    String rawKey,
  ) {
    if (rawKey.isEmpty ||
        rawKey == '(all)' ||
        // Database collections are also filled by relations and imports.
        _collection.hasMatch(rawKey) ||
        rawKey.contains('{') ||
        rawKey.contains(r'$') ||
        rawKey.contains('(') ||
        rawKey.contains('[') ||
        rawKey.contains(' ')) {
      return null;
    }

    // Resolve static/top-level constant if `rawKey` is a constant name.
    final cls = asString(op['c']);
    final constVal = context.resolveConstString(rawKey, inClass: cls);
    if (constVal != null) return constVal;

    // Verify in IR/source that `rawKey` was actually a string literal or a known
    // constant, not an arbitrary parameter like `key` or `name`.
    final file = asString(op['f']);
    final line = asInt(op['l']);
    if (file != null && line != null) {
      final irFile = context.irByFile[file];
      if (irFile != null) {
        final literalAtLine = asMapList(
          irFile['strs'],
        ).any((s) => asInt(s['l']) == line && asString(s['s']) == rawKey);
        if (literalAtLine) return rawKey;
      }
      final src = context.readFile(file);
      if (src != null) {
        final lines = src.split('\n');
        if (line >= 1 && line <= lines.length) {
          final lineText = lines[line - 1];
          if (lineText.contains("'$rawKey'") ||
              lineText.contains('"$rawKey"')) {
            return rawKey;
          }
          // If the source has a bare identifier that is not a known constant,
          // treat it as dynamic.
          return null;
        }
      }
    }

    // Without source or IR strings (e.g. minimal unit-test fixtures), reject
    // generic variable names like `key` or `_key` or `foo.bar`.
    if (rawKey.contains('.') ||
        rawKey.startsWith('_') ||
        const {'key', 'k', 'name', 'id', 'path'}.contains(rawKey)) {
      return null;
    }
    return rawKey;
  }

  Set<String> _findKeysWrittenOrPassedElsewhere(
    RuleContext context,
    Set<String> candidateKeys, {
    required bool hasDynamicWrite,
  }) {
    final safe = <String>{};
    for (final file in context.ir) {
      for (final cls in asMapList(file['classes'])) {
        for (final m in asMapList(cls['m'])) {
          for (final op in asMapList(m['ops'])) {
            final opName = asString(op['n']) ?? '';
            final isWrite =
                _writeOps.contains(opName) ||
                opName.toLowerCase().startsWith('set') ||
                opName.toLowerCase().startsWith('save') ||
                opName.toLowerCase().startsWith('write') ||
                opName.toLowerCase().startsWith('store');
            if (!isWrite && !hasDynamicWrite) continue;

            final str = asString(op['s']);
            if (str != null && candidateKeys.contains(str) && isWrite) {
              safe.add(str);
            }
            for (final arg in asStringList(op['pa'])) {
              final resolved = context.resolveConstString(
                arg,
                inClass: asString(cls['n']),
              );
              if (resolved != null &&
                  candidateKeys.contains(resolved) &&
                  isWrite) {
                safe.add(resolved);
              }
            }
          }
        }
      }
    }
    return safe;
  }
}

/// Reports authentication tokens, passwords, or API secrets written to
/// unencrypted local storage such as `SharedPreferences`.
class TokenStoredUnencryptedRule extends Rule {
  const TokenStoredUnencryptedRule();

  @override
  String get id => 'token-stored-unencrypted';

  @override
  String get summary =>
      'An authentication token, password, or secret is written to unencrypted SharedPreferences instead of secure storage.';

  static const Set<String> _stringWriteOps = {
    'setString',
    'setStringList',
    'write',
    'put',
  };

  static final RegExp _unencryptedReceiver = RegExp(
    r'(sharedPreferences|prefs|SharedPreferences|getStorage|GetStorage)',
    caseSensitive: false,
  );

  static final RegExp _secureReceiver = RegExp(
    r'(secure|keychain|keystore|encrypted|vault)',
    caseSensitive: false,
  );

  static final RegExp _sensitiveKeyPattern = RegExp(
    r'(^|[_\-.\s])(token|access_?token|refresh_?token|auth_?token|id_?token|jwt|password|passwd|passcode|secret|api_?key|private_?key|session_?token|session_?id|bearer|auth_?secret|client_?secret)($|[_\-.\s])',
    caseSensitive: false,
  );

  static final RegExp _safeKeyMetadata = RegExp(
    r'(expiry|expires|expired|timestamp|time|date|count|enabled|flag|has_|is_|fcm|push|apns|device|notification|messaging|csrf|remember|prompt|hint|shown)',
    caseSensitive: false,
  );

  @override
  Iterable<Finding> run(RuleContext context) {
    final byKey = <String, List<Evidence>>{};

    for (final op in context.storeOps) {
      final method = asString(op['op']) ?? '';
      if (!_stringWriteOps.contains(method)) continue;

      final receiver = asString(op['on']) ?? '';
      if (_secureReceiver.hasMatch(receiver)) continue;
      if (!_unencryptedReceiver.hasMatch(receiver)) continue;

      final rawKey = asString(op['k'])?.trim() ?? '';
      final resolvedKey =
          context.resolveConstString(rawKey, inClass: asString(op['c'])) ??
          rawKey;
      if (!_isSensitiveKey(resolvedKey)) continue;

      final file = asString(op['f']);
      final line = asInt(op['l']) ?? 1;
      if (file == null || file.isEmpty) continue;
      (byKey[resolvedKey] ??= []).add(Evidence(file, line));
    }

    return [
      for (final entry in byKey.entries)
        Finding(
          rule: id,
          severity: Severity.risk,
          title:
              'Sensitive key "${entry.key}" is stored in unencrypted storage',
          detail:
              '"${entry.key}" is written to unencrypted preferences rather than '
              'OS-backed secure storage, leaving credentials readable on rooted or backed-up devices.',
          evidence: dedupeEvidence(entry.value),
          fix:
              'Store "${entry.key}" in FlutterSecureStorage (Keychain/Keystore) instead of SharedPreferences.',
        ),
    ];
  }

  static bool _isSensitiveKey(String key) {
    if (key.isEmpty || key == '(all)') return false;
    // Normalize camelCase to snake_case so `accessToken` matches `access_token`.
    final normalized = key.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (m) => '${m.group(1)}_${m.group(2)}',
    );
    if (_safeKeyMetadata.hasMatch(normalized)) return false;
    return _sensitiveKeyPattern.hasMatch(normalized);
  }
}

/// Reports logging calls that interpolate or pass sensitive variables such as
/// passwords, auth tokens, or secrets.
class SensitiveDataLoggedRule extends Rule {
  const SensitiveDataLoggedRule();

  @override
  String get id => 'sensitive-data-logged';

  @override
  String get summary =>
      'Code passes a sensitive variable or expression (such as a password, token, or secret) to a logging call.';

  static const Set<String> _topLevelLoggers = {'print', 'debugPrint', 'log'};

  static const Set<String> _loggerMethods = {
    'log',
    'fine',
    'finer',
    'finest',
    'config',
    'info',
    'warning',
    'severe',
    'shout',
    'd',
    'i',
    'w',
    'e',
    'v',
    't',
    'f',
    'debug',
    'error',
    'warn',
    'trace',
    'verbose',
    'wtf',
  };

  static final RegExp _loggerTargetPattern = RegExp(
    r'(^|\.)(_?log|_?logger|developer|Logger)$',
    caseSensitive: false,
  );

  static final RegExp _sensitiveIdentPattern = RegExp(
    r'(^|_)(password|passwd|passcode|secret|token|access_?token|refresh_?token|auth_?token|id_?token|jwt|api_?key|private_?key|client_?secret|credit_?card|card_?number|cvv|ssn|authorization|bearer|cookie|pin_?code)$',
    caseSensitive: false,
  );

  static final RegExp _safeIdentPattern = RegExp(
    r'(^|_)(has_|is_|expiry|expires|expired|type|error|err|message|msg|count|length|len|valid|hint|label|field|controller|fcm|push|device|notification|messaging|key_?name)',
    caseSensitive: false,
  );

  static bool isSensitiveIdentifier(String name) {
    final normalized = name.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (m) => '${m.group(1)}_${m.group(2)}',
    );
    if (_safeIdentPattern.hasMatch(normalized)) return false;
    return _sensitiveIdentPattern.hasMatch(normalized);
  }

  @override
  Iterable<Finding> run(RuleContext context) {
    final hitsByFile = <String, List<_SensitiveLogHit>>{};

    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      if (filePath.isEmpty) continue;

      final parsed = context.parseFile(filePath);
      if (parsed != null) {
        final visitor = _SensitiveLogAstVisitor(lineInfo: parsed.lineInfo);
        parsed.unit.accept(visitor);
        if (visitor.hits.isNotEmpty) {
          hitsByFile[filePath] = visitor.hits;
        }
      } else {
        final irHits = _scanFileIr(file);
        if (irHits.isNotEmpty) {
          hitsByFile[filePath] = irHits;
        }
      }
    }

    final findings = <Finding>[];
    for (final entry in hitsByFile.entries) {
      final filePath = entry.key;
      final hits = entry.value;
      final labels = hits.map((h) => h.ident).toSet().toList()..sort();
      final evidence = dedupeEvidence([
        for (final h in hits) Evidence(filePath, h.line),
      ]);
      findings.add(
        Finding(
          rule: id,
          severity: Severity.risk,
          title:
              'Sensitive value (${labels.take(3).join(', ')}) is written to logs',
          detail:
              'Logging calls in ${filePath.split('/').last} output '
              '${labels.join(', ')}, which can expose credentials or secrets in device logs and crash reports.',
          evidence: evidence,
          fix:
              'Remove ${labels.join(', ')} from log output or redact it before logging.',
        ),
      );
    }
    return findings;
  }

  List<_SensitiveLogHit> _scanFileIr(Map<String, Object?> file) {
    final hits = <_SensitiveLogHit>[];
    void scanOps(List<Map<String, Object?>> ops) {
      for (final op in ops) {
        final name = asString(op['n']) ?? '';
        final target = asString(op['t']);
        final cond = asString(op['if']) ?? '';
        if (cond.contains('kDebugMode')) continue;

        final isLog =
            (target == null && _topLevelLoggers.contains(name)) ||
            (target != null &&
                _loggerMethods.contains(name) &&
                _loggerTargetPattern.hasMatch(target));
        if (!isLog) continue;

        final line = asInt(op['l']) ?? 1;
        for (final arg in asStringList(op['pa'])) {
          final found = _findSensitiveExprInSource(arg);
          if (found != null) {
            hits.add(_SensitiveLogHit(found, line));
            break;
          }
        }
      }
    }

    for (final cls in asMapList(file['classes'])) {
      for (final m in asMapList(cls['m'])) {
        scanOps(asMapList(m['ops']));
      }
    }
    for (final fn in asMapList(file['funcs'])) {
      scanOps(asMapList(fn['ops']));
    }
    return hits;
  }

  String? _findSensitiveExprInSource(String expr) {
    final trimmed = expr.trim();
    // Plain non-interpolated string literal -> safe prose.
    if ((trimmed.startsWith("'") && trimmed.endsWith("'") ||
            trimmed.startsWith('"') && trimmed.endsWith('"')) &&
        !trimmed.contains(r'$')) {
      return null;
    }
    // Extract interpolated expressions `$ident` or `${...}`.
    if (trimmed.contains(r'$')) {
      for (final m in RegExp(
        r'\$\{([^}]+)\}|\$([a-zA-Z_]\w*)',
      ).allMatches(trimmed)) {
        final sub = (m.group(1) ?? m.group(2) ?? '').trim();
        if (sub.endsWith('.length') ||
            sub.endsWith('.isEmpty') ||
            sub.endsWith('.isNotEmpty') ||
            sub.contains('== null') ||
            sub.contains('!= null')) {
          continue;
        }
        final tail = sub.split('.').last.replaceAll(RegExp(r'[^\w]'), '');
        if (isSensitiveIdentifier(tail)) return tail;
      }
      return null;
    }
    if (trimmed.endsWith('.length') ||
        trimmed.endsWith('.isEmpty') ||
        trimmed.endsWith('.isNotEmpty') ||
        trimmed.contains('== null') ||
        trimmed.contains('!= null')) {
      return null;
    }
    final tail = trimmed.split('.').last.replaceAll(RegExp(r'[^\w]'), '');
    return isSensitiveIdentifier(tail) ? tail : null;
  }
}

class _SensitiveLogHit {
  const _SensitiveLogHit(this.ident, this.line);

  final String ident;
  final int line;
}

class _SensitiveLogAstVisitor extends RecursiveAstVisitor<void> {
  _SensitiveLogAstVisitor({required this.lineInfo});

  final dynamic lineInfo;
  final List<_SensitiveLogHit> hits = [];
  int _debugGuardDepth = 0;

  int _line(AstNode node) =>
      lineInfo.getLocation(node.offset).lineNumber as int;

  @override
  void visitAssertStatement(AssertStatement node) {
    // Logging inside assert() is stripped in release builds.
  }

  @override
  void visitIfStatement(IfStatement node) {
    final condSrc = node.expression.toSource();
    final isDebugOnly =
        condSrc == 'kDebugMode' || condSrc.contains('kDebugMode');
    if (isDebugOnly) {
      _debugGuardDepth++;
      node.thenStatement.accept(this);
      _debugGuardDepth--;
      node.elseStatement?.accept(this);
      return;
    }
    super.visitIfStatement(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_debugGuardDepth == 0) {
      final name = node.methodName.name;
      final targetSrc = node.realTarget?.toSource();
      final isLog =
          (targetSrc == null &&
              SensitiveDataLoggedRule._topLevelLoggers.contains(name)) ||
          (targetSrc != null &&
              SensitiveDataLoggedRule._loggerMethods.contains(name) &&
              SensitiveDataLoggedRule._loggerTargetPattern.hasMatch(targetSrc));
      if (isLog) {
        final finder = _SensitiveExprFinder();
        node.argumentList.accept(finder);
        if (finder.found != null) {
          hits.add(_SensitiveLogHit(finder.found!, _line(node)));
        }
      }
    }
    super.visitMethodInvocation(node);
  }
}

class _SensitiveExprFinder extends RecursiveAstVisitor<void> {
  String? found;

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    // Plain string prose is never flagged.
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    // `'registering fcmToken: $token'` names a push or device token, which is
    // an identifier rather than a credential.
    final prose = node.elements
        .whereType<InterpolationString>()
        .map((e) => e.value)
        .join();
    if (RegExp(r'fcm|push|apns|device', caseSensitive: false).hasMatch(prose)) {
      return;
    }
    for (final element in node.elements) {
      if (element is InterpolationExpression) {
        element.expression.accept(this);
      }
    }
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final op = node.operator.lexeme;
    if (op == '==' || op == '!=') {
      // Null/equality checks like `token != null` only log a boolean.
      return;
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    final prop = node.propertyName.name;
    if (_isSafeMetadataProperty(prop)) return;
    if (SensitiveDataLoggedRule.isSensitiveIdentifier(prop)) {
      found ??= prop;
      return;
    }
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    final prop = node.identifier.name;
    if (_isSafeMetadataProperty(prop)) return;
    if (SensitiveDataLoggedRule.isSensitiveIdentifier(prop)) {
      found ??= prop;
      return;
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    final idx = node.index;
    if (idx is SimpleStringLiteral &&
        SensitiveDataLoggedRule.isSensitiveIdentifier(idx.value)) {
      found ??= idx.value;
      return;
    }
    super.visitIndexExpression(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.parent is Label) return;
    if (node.parent is NamedArgument &&
        identical((node.parent as NamedArgument).name, node)) {
      return;
    }
    if (SensitiveDataLoggedRule.isSensitiveIdentifier(node.name)) {
      found ??= node.name;
    }
  }

  static bool _isSafeMetadataProperty(String prop) => const {
    'length',
    'isEmpty',
    'isNotEmpty',
    'runtimeType',
    'hashCode',
  }.contains(prop);
}

/// Reports hardcoded cleartext `http://` URLs pointing to remote hosts.
class CleartextHttpUrlRule extends Rule {
  const CleartextHttpUrlRule();

  @override
  String get id => 'cleartext-http-url';

  @override
  String get summary =>
      'Code contains a hardcoded cleartext http:// URL pointing to a remote host.';

  static final RegExp _httpUrlPattern = RegExp(
    r'http://([a-zA-Z0-9.-]+)(?::\d+)?(?:/[^\s]*)?',
  );

  static const Set<String> _ignoredNamespaceHosts = {
    'www.w3.org',
    'w3.org',
    'schemas.android.com',
    'schemas.xmlsoap.org',
    'ns.adobe.com',
    'purl.org',
    'creativecommons.org',
    'www.apache.org',
    'apache.org',
    'opensource.org',
    'www.apple.com',
    'apple.com',
  };

  static const Set<String> _stringCheckCalls = {
    'startsWith',
    'endsWith',
    'contains',
    'replaceFirst',
    'replaceAll',
    'indexOf',
    'RegExp',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    final byUrl = <String, List<Evidence>>{};

    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      if (filePath.isEmpty) continue;

      for (final strEntry in asMapList(file['strs'])) {
        final s = asString(strEntry['s']);
        final line = asInt(strEntry['l']) ?? 1;
        final call = asString(strEntry['call']) ?? '';
        if (s == null || !s.contains('http://')) continue;
        if (_isStringCheckCall(call)) continue;

        final url = _extractRemoteHttpUrl(s);
        if (url != null) {
          (byUrl[url] ??= []).add(Evidence(filePath, line));
        }
      }

      // Also check top-level vars in case `strs` was omitted in minimal IR.
      for (final v in asMapList(file['vars'])) {
        final s = asString(v['s']);
        final line = asInt(v['l']) ?? 1;
        if (s == null || !s.contains('http://')) continue;
        final url = _extractRemoteHttpUrl(s);
        if (url != null) {
          (byUrl[url] ??= []).add(Evidence(filePath, line));
        }
      }
    }

    return [
      for (final entry in byUrl.entries)
        Finding(
          rule: id,
          severity: Severity.risk,
          title: 'Cleartext HTTP URL "${entry.key}" is hardcoded',
          detail:
              '"${entry.key}" uses unencrypted HTTP instead of HTTPS, which exposes '
              'traffic in transit and is blocked by default on iOS and Android.',
          evidence: dedupeEvidence(entry.value),
          fix: 'Switch "${entry.key}" to HTTPS.',
        ),
    ];
  }

  static bool _isStringCheckCall(String call) {
    final method = call.split('.').last;
    return _stringCheckCalls.contains(method);
  }

  static String? _extractRemoteHttpUrl(String raw) {
    final match = _httpUrlPattern.firstMatch(raw);
    if (match == null) return null;
    final host = match.group(1)!.toLowerCase();
    // Require a real domain/host (must contain a dot, not bare `http://`).
    if (!host.contains('.')) return null;
    if (_ignoredNamespaceHosts.contains(host)) return null;
    if (_isLocalHost(host)) return null;
    return match.group(0)!;
  }
}

/// Reports hardcoded URLs pointing to localhost or private local-network IP
/// addresses.
class LocalServerUrlRule extends Rule {
  const LocalServerUrlRule();

  @override
  String get id => 'local-server-url';

  @override
  String get summary =>
      'Code contains a hardcoded URL pointing to localhost or a private local network address.';

  static final RegExp _urlPattern = RegExp(
    r'(?:https?|wss?)://(\[::1\]|[a-zA-Z0-9.-]+)(?::\d+)?(?:/[^\s]*)?',
  );

  static const Set<String> _stringCheckCalls = {
    'startsWith',
    'endsWith',
    'contains',
    'replaceFirst',
    'replaceAll',
    'indexOf',
    'RegExp',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    final byUrl = <String, List<Evidence>>{};

    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      if (filePath.isEmpty) continue;

      final debugGuardedLines = _debugGuardedLines(context, filePath);

      for (final v in asMapList(file['vars'])) {
        final s = asString(v['s']);
        final line = asInt(v['l']) ?? 1;
        if (s == null || debugGuardedLines.contains(line)) continue;
        final url = _extractLocalUrl(s);
        if (url != null) {
          (byUrl[url] ??= []).add(Evidence(filePath, line));
        }
      }

      for (final strEntry in asMapList(file['strs'])) {
        final s = asString(strEntry['s']);
        final line = asInt(strEntry['l']) ?? 1;
        final call = asString(strEntry['call']) ?? '';
        if (s == null || debugGuardedLines.contains(line)) continue;
        if (_stringCheckCalls.contains(call.split('.').last)) continue;
        final url = _extractLocalUrl(s);
        if (url != null) {
          (byUrl[url] ??= []).add(Evidence(filePath, line));
        }
      }
    }

    return [
      for (final entry in byUrl.entries)
        Finding(
          rule: id,
          severity: Severity.risk,
          title: 'Server URL points to local address "${entry.key}"',
          detail:
              '"${entry.key}" targets a local or private-network machine, which '
              'will not be reachable from users\' devices in release builds.',
          evidence: dedupeEvidence(entry.value),
          fix:
              'Load the server URL from build configuration or point it at a reachable production host.',
        ),
    ];
  }

  static String? _extractLocalUrl(String raw) {
    final match = _urlPattern.firstMatch(raw);
    if (match == null) return null;
    final host = match.group(1)!.toLowerCase();
    if (!_isLocalHost(host)) return null;
    return match.group(0)!;
  }

  Set<int> _debugGuardedLines(RuleContext context, String filePath) {
    final parsed = context.parseFile(filePath);
    if (parsed == null) return const {};
    final lines = <int>{};
    final collector = _DebugLineCollector(parsed.lineInfo, lines);
    parsed.unit.accept(collector);
    return lines;
  }
}

class _DebugLineCollector extends RecursiveAstVisitor<void> {
  _DebugLineCollector(this.lineInfo, this.lines);

  final dynamic lineInfo;
  final Set<int> lines;

  @override
  void visitIfStatement(IfStatement node) {
    if (node.expression.toSource().contains('kDebugMode')) {
      final start =
          lineInfo.getLocation(node.thenStatement.offset).lineNumber as int;
      final end =
          lineInfo.getLocation(node.thenStatement.end).lineNumber as int;
      for (var l = start; l <= end; l++) {
        lines.add(l);
      }
      node.elseStatement?.accept(this);
      return;
    }
    super.visitIfStatement(node);
  }
}

bool _isLocalHost(String host) {
  if (host == 'localhost' ||
      host == '0.0.0.0' ||
      host == '[::1]' ||
      host == '::1' ||
      host.endsWith('.local')) {
    return true;
  }
  if (RegExp(r'^127\.\d+\.\d+\.\d+$').hasMatch(host)) return true;
  if (RegExp(r'^10\.\d+\.\d+\.\d+$').hasMatch(host)) return true;
  if (RegExp(r'^192\.168\.\d+\.\d+$').hasMatch(host)) return true;
  if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.\d+\.\d+$').hasMatch(host)) {
    return true;
  }
  return false;
}
