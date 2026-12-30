/// Line numbers of offsets in a source text.
library;

/// Finds line numbers by offset.
class LineFinder {
  /// Indexes the line starts of [_source].
  LineFinder(this._source) {
    for (var i = 0; i < _source.length; i++) {
      if (_source.codeUnitAt(i) == 0x0a) _starts.add(i + 1);
    }
  }

  final String _source;
  final List<int> _starts = [0];

  /// The 1-based line that holds [offset].
  int lineAt(int offset) {
    var low = 0;
    var high = _starts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (_starts[middle] <= offset) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low + 1;
  }

  /// Whether [offset] follows `//` at the start of its line.
  bool isComment(int offset) => _source
      .substring(_starts[lineAt(offset) - 1], offset)
      .trimLeft()
      .startsWith('//');
}
