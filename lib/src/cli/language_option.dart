/// The `--languages` option of the commands that write a report.
library;

import 'package:args/args.dart';

import '../atlas.dart';
import '../scan/atlas_exception.dart';
import '../texts/language_filter.dart';

const String _name = 'languages';

/// Adds `--languages en,fa` to [parser].
void addLanguagesOption(ArgParser parser) => parser.addMultiOption(
  _name,
  valueHelp: 'en,fa',
  help: 'Show only these translation languages in the report (default: all).',
);

/// The languages asked for in [arguments], or null when the option is absent.
///
/// Warns on [err] about codes the project does not have, and throws an
/// [AtlasException] when it has none of them.
List<String>? requestedLanguages(
  ArgResults arguments,
  Atlas atlas,
  StringSink err,
) {
  if (!arguments.wasParsed(_name)) return null;
  final requested = [
    for (final code in arguments.multiOption(_name))
      if (code.trim().isNotEmpty) code.trim(),
  ];
  final available = availableLanguages(atlas.map, atlas.code);
  final selection = LanguageSelection.of(available, requested);
  final has = available.isEmpty
      ? 'This project has no translations.'
      : 'Available: ${(available.toList()..sort()).join(', ')}.';
  if (selection.kept.isEmpty) {
    throw AtlasException('No language matches --$_name. $has');
  }
  if (selection.unknown.isNotEmpty) {
    err.writeln(
      'Warning: no translations for ${selection.unknown.join(', ')}. $has',
    );
  }
  return requested;
}
