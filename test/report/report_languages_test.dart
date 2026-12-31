import 'dart:io';

import 'package:flutter_atlas/src/report/assets.g.dart';
import 'package:test/test.dart';

import '../../tool/ui_messages.dart';

/// The language codes offered by the page, without English.
Set<String> _offeredLanguages() {
  final script = File('web/js/00-i18n.js').readAsStringSync();
  final list = RegExp(
    r'const UI_LANGUAGES = \[(.*?)\n  \];',
    dotAll: true,
  ).firstMatch(script)![1]!;
  return {
    for (final match in RegExp(r"\['([\w-]+)'").allMatches(list)) match[1]!,
  }..remove('en');
}

void main() {
  final messages = readUiMessages();
  final catalogs = readCatalogs();

  test('every text of the page can be found by the message tool', () {
    expect(messages.problems, isEmpty);
    expect(messages.keys, isNotEmpty);
  });

  test('every offered language has a catalog, and the other way round', () {
    expect(catalogs.keys.toSet(), _offeredLanguages());
  });

  for (final MapEntry(key: language, value: catalog) in catalogs.entries) {
    test('$language translates every text and keeps its slots', () {
      expect(checkCatalog(language, catalog, messages), isEmpty);
    });
  }

  test('the translations are embedded before the script that reads them', () {
    final catalogsAt = reportJs.indexOf('const UI_CATALOGS = {');

    expect(catalogsAt, greaterThan(0));
    expect(catalogsAt, lessThan(reportJs.indexOf('const UI_LANG_KEY')));
    for (final language in catalogs.keys) {
      expect(reportJs, contains('"$language": ['));
    }
  });

  group('checkCatalog', () {
    const sample = UiMessages(
      ['Open menu', '{n} pages', 'In {name}'],
      {'{n} pages': '{n} page'},
      [],
    );

    test('reports missing, unused and changed texts', () {
      expect(
        checkCatalog('de', {
          '{n} pages': {'one': '{n} Seite', 'other': '{n} Seiten'},
          'In {name}': 'In {nom}',
          'Old': 'Alt',
        }, sample),
        [
          'missing: Open menu',
          'different {slots}: In {name} -> In {nom}',
          'unused: Old',
        ],
      );
    });

    test('asks for the plural forms of the language', () {
      expect(
        checkCatalog('ru', {
          'Open menu': 'Открыть меню',
          '{n} pages': {'one': '{n} страница', 'other': '{n} страницы'},
          'In {name}': 'В {name}',
        }, sample),
        ['needs the forms one, few, many, other: {n} pages'],
      );
    });

    test('takes one text for every count where the language has one form', () {
      expect(
        checkCatalog('ja', {
          'Open menu': 'メニューを開く',
          '{n} pages': '{n} ページ',
          'In {name}': '{name} 内',
        }, sample),
        isEmpty,
      );
    });
  });
}
