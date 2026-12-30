import 'package:flutter_atlas/src/texts/language_filter.dart';
import 'package:test/test.dart';

Map<String, Object?> code() => {
  'texts': {
    'langs': ['en', 'de', 'pt_BR'],
    'keys': [
      {
        'k': 'hello',
        'v': {'en': 'Hello', 'de': 'Hallo', 'pt_BR': 'Olá'},
        'u': [
          [0, 1],
        ],
      },
      {
        'k': 'onlyGerman',
        'v': {'de': 'Nur'},
      },
    ],
    'fixed': <Object?>[],
  },
};

Map<String, Object?> map() => {
  'i18n': {
    'total': 2,
    'langs': [
      {'c': 'en', 'n': 1},
      {'c': 'de', 'n': 2},
      {'c': 'fa', 'n': 2},
    ],
    'sample': [
      {
        'k': 'hello',
        'v': {'en': 'Hello', 'de': 'Hallo'},
      },
    ],
    'rtl': ['fa'],
  },
};

void main() {
  test('matches codes by case, separator and bare language', () {
    final selection = LanguageSelection.of(
      ['en', 'de', 'pt_BR'],
      ['EN', 'pt', 'xx'],
    );
    expect(selection.kept, ['en', 'pt_BR']);
    expect(selection.omitted, ['de']);
    expect(selection.unknown, ['xx']);
    expect(LanguageSelection.of(['pt', 'pt_BR'], ['pt']).kept, ['pt']);
    expect(LanguageSelection.of(['pt_BR'], ['pt-br']).kept, ['pt_BR']);
  });

  test('keeps only the asked languages and says which are left out', () {
    final original = code();
    final shown = filterLanguages(
      map: map(),
      code: original,
      languages: ['en'],
    );
    final texts = shown.code['texts']! as Map;
    expect(texts['langs'], ['en']);
    expect(texts['omitted'], ['de', 'pt_BR', 'fa']);
    final keys = texts['keys'] as List;
    expect((keys[0] as Map)['v'], {'en': 'Hello'});
    expect((keys[0] as Map)['u'], isNotEmpty);
    // The key stays, so the count of keys is still true.
    expect((keys[1] as Map)['v'], isEmpty);
    final summary = shown.map['i18n']! as Map;
    expect(summary['total'], 2);
    expect(summary['langs'], [
      {'c': 'en', 'n': 1},
    ]);
    expect(((summary['sample'] as List).single as Map)['v'], {'en': 'Hello'});
    expect(summary['rtl'], isEmpty);
    expect(original, code(), reason: 'the saved map keeps everything');
  });

  test('asking for every language changes nothing', () {
    final original = code();
    final shown = filterLanguages(
      map: const {},
      code: original,
      languages: ['en', 'de', 'pt_BR'],
    );
    expect(shown.code, same(original));
  });
}
