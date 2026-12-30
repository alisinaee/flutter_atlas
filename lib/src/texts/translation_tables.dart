/// Translations collected from the formats of the supported packages.
library;

/// A translation source that could not be read, with where it is.
class TextProblem {
  /// Creates a problem at [line] of the project-relative [file].
  const TextProblem(this.file, this.line, this.why);

  /// Project-relative path.
  final String file;

  /// 1-based line.
  final int line;

  /// What could not be read.
  final String why;
}

/// Keys and values by language.
class TranslationTables {
  /// Language code to key to text.
  final Map<String, Map<String, String>> byLanguage = {};

  /// What was found but could not be read.
  final List<TextProblem> problems = [];

  /// The language the other ones translate, when the package names it.
  String? baseLanguage;

  /// The table of [language], created when new.
  Map<String, String> language(String language) =>
      byLanguage.putIfAbsent(language, () => {});

  /// Every key of every language.
  Set<String> get keys => {
    for (final table in byLanguage.values) ...table.keys,
  };
}
