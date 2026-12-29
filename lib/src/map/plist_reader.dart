/// Lightweight XML property list (`.plist` / `.entitlements`) reader.
///
/// Supports `<dict>`, `<array>`, `<string>`, `<integer>`, `<real>`, `<true/>`,
/// `<false/>`, `<data>`, `<date>`, XML comments, and standard XML character
/// entities without adding external dependencies.
library;

/// Parses an XML plist document into a Dart [Map<String, Object?>].
///
/// Returns an empty map if the input is empty or not a valid plist dictionary.
Map<String, Object?> parseXmlPlist(String content) {
  if (content.trim().isEmpty) return const {};
  try {
    final parser = _PlistParser(content);
    final root = parser.parseRoot();
    if (root is Map<String, Object?>) return root;
    return const {};
  } catch (_) {
    return const {};
  }
}

class _PlistParser {
  _PlistParser(this._src);

  final String _src;
  int _pos = 0;

  Object? parseRoot() {
    while (_skipIgnorable()) {
      if (_pos >= _src.length) return null;
      if (_peekStartsWith('<plist')) {
        _advancePast('>');
        _skipIgnorable();
        return _parseValue();
      }
      if (_peekStartsWith('<dict')) {
        return _parseValue();
      }
      _pos++;
    }
    return null;
  }

  Object? _parseValue() {
    _skipIgnorable();
    if (_pos >= _src.length || _src[_pos] != '<') return null;

    if (_peekStartsWith('</')) return null;

    final tagStart = _pos;
    final tagEnd = _src.indexOf('>', tagStart);
    if (tagEnd < 0) return null;

    final rawTag = _src.substring(tagStart + 1, tagEnd).trim();
    final selfClosing = rawTag.endsWith('/');
    final tagName = (selfClosing
            ? rawTag.substring(0, rawTag.length - 1).trim()
            : rawTag)
        .split(RegExp(r'\s+'))
        .first;
    _pos = tagEnd + 1;

    switch (tagName) {
      case 'true':
        return true;
      case 'false':
        return false;
      case 'string':
      case 'date':
      case 'data':
        if (selfClosing) return '';
        return _decodeEntities(_readUntilCloseTag(tagName));
      case 'integer':
        if (selfClosing) return 0;
        final text = _readUntilCloseTag(tagName).trim();
        return int.tryParse(text) ?? 0;
      case 'real':
        if (selfClosing) return 0.0;
        final text = _readUntilCloseTag(tagName).trim();
        return double.tryParse(text) ?? 0.0;
      case 'dict':
        if (selfClosing) return <String, Object?>{};
        return _parseDict();
      case 'array':
        if (selfClosing) return <Object?>[];
        return _parseArray();
      default:
        if (!selfClosing) {
          _readUntilCloseTag(tagName);
        }
        return null;
    }
  }

  Map<String, Object?> _parseDict() {
    final result = <String, Object?>{};
    while (true) {
      _skipIgnorable();
      if (_pos >= _src.length) break;
      if (_peekStartsWith('</dict>')) {
        _pos += '</dict>'.length;
        break;
      }
      if (!_peekStartsWith('<key>')) {
        // Unexpected tag inside dict: bail cleanly.
        break;
      }
      _pos += '<key>'.length;
      final key = _decodeEntities(_readUntilCloseTag('key'));
      final value = _parseValue();
      result[key] = value;
    }
    return result;
  }

  List<Object?> _parseArray() {
    final result = <Object?>[];
    while (true) {
      _skipIgnorable();
      if (_pos >= _src.length) break;
      if (_peekStartsWith('</array>')) {
        _pos += '</array>'.length;
        break;
      }
      final value = _parseValue();
      if (value == null && _peekStartsWith('</array>')) {
        _pos += '</array>'.length;
        break;
      }
      result.add(value);
    }
    return result;
  }

  String _readUntilCloseTag(String tagName) {
    final closeTag = '</$tagName>';
    final end = _src.indexOf(closeTag, _pos);
    if (end < 0) {
      final rest = _src.substring(_pos);
      _pos = _src.length;
      return rest;
    }
    final content = _src.substring(_pos, end);
    _pos = end + closeTag.length;
    return content;
  }

  bool _skipIgnorable() {
    while (_pos < _src.length) {
      final ch = _src.codeUnitAt(_pos);
      if (ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D) {
        _pos++;
        continue;
      }
      if (_peekStartsWith('<!--')) {
        final end = _src.indexOf('-->', _pos + 4);
        _pos = end < 0 ? _src.length : end + 3;
        continue;
      }
      if (_peekStartsWith('<?')) {
        final end = _src.indexOf('?>', _pos + 2);
        _pos = end < 0 ? _src.length : end + 2;
        continue;
      }
      if (_peekStartsWith('<!DOCTYPE') || _peekStartsWith('<!doctype')) {
        _advancePast('>');
        continue;
      }
      return true;
    }
    return false;
  }

  bool _peekStartsWith(String prefix) {
    if (_pos + prefix.length > _src.length) return false;
    return _src.startsWith(prefix, _pos);
  }

  void _advancePast(String needle) {
    final idx = _src.indexOf(needle, _pos);
    _pos = idx < 0 ? _src.length : idx + needle.length;
  }

  static String _decodeEntities(String raw) {
    if (!raw.contains('&')) return raw;
    return raw
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAllMapped(_numericEntityPattern, (m) {
          final isHex = m.group(1) != null;
          final digits = m.group(2)!;
          final code = int.tryParse(digits, radix: isHex ? 16 : 10);
          return code == null ? m.group(0)! : String.fromCharCode(code);
        });
  }

  static final RegExp _numericEntityPattern =
      RegExp(r'&#(x)?([0-9a-fA-F]+);');
}
