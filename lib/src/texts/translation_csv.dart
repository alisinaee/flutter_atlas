/// CSV translation files: the first column is the key and the header names one
/// language per further column.
library;

import 'translation_tables.dart';

final RegExp _locale = RegExp(r'^[a-z]{2,3}(?:[_-][A-Za-z]{2,4}){0,2}$');

/// One record and the line it starts on.
typedef CsvRow = ({int line, List<String> cells});

/// Splits [text] into records; quoted fields may hold commas, newlines and
/// doubled quotes. Gives the line of a quote that is never closed instead.
({List<CsvRow> rows, int? unclosedAt}) parseCsv(String text) {
  final rows = <CsvRow>[];
  var cells = <String>[];
  final cell = StringBuffer();
  var line = 1;
  var start = 1;
  int? quoteLine;
  void endCell() {
    cells.add(cell.toString());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (cells.any((c) => c.isNotEmpty)) rows.add((line: start, cells: cells));
    cells = [];
  }

  final source = text.startsWith('\uFEFF') ? text.substring(1) : text;
  for (var i = 0; i < source.length; i++) {
    final char = source[i];
    if (char == '\n') line++;
    if (quoteLine != null) {
      if (char != '"') {
        cell.write(char);
      } else if (i + 1 < source.length && source[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoteLine = null;
      }
    } else if (char == '"' && cell.isEmpty) {
      quoteLine = line;
    } else if (char == ',') {
      endCell();
    } else if (char == '\n') {
      endRow();
      start = line;
    } else if (char != '\r') {
      cell.write(char);
    }
  }
  endRow();
  return (rows: rows, unclosedAt: quoteLine);
}

/// Adds the CSV file [path] to [tables]. A file whose header does not name
/// languages is not a translation file and is left alone.
void readCsvTranslations(String path, String text, TranslationTables tables) {
  final csv = parseCsv(text);
  final header = csv.rows.firstOrNull?.cells;
  if (header == null || header.length < 2) return;
  final languages = [for (final cell in header.skip(1)) cell.trim()];
  if (!languages.every(_locale.hasMatch)) return;
  final unclosed = csv.unclosedAt;
  if (unclosed != null) {
    tables.problems.add(
      TextProblem(path, unclosed, 'translation file cannot be parsed'),
    );
    return;
  }
  for (final row in csv.rows.skip(1)) {
    final key = row.cells.first.trim();
    if (key.isEmpty) continue;
    for (var i = 1; i < row.cells.length && i <= languages.length; i++) {
      if (row.cells[i].isNotEmpty) {
        tables.language(languages[i - 1])[key] = row.cells[i];
      }
    }
  }
}
