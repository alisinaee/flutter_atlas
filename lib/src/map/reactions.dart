/// Maps Bloc/state `state is <StateClass>` listener and builder branches to
/// concise per-state UI reaction descriptions.
library;

import 'ir_types.dart';
import 'symbol_index.dart';
import 'util.dart';
import 'wireframes.dart';

/// A UI reaction triggered when a listener/builder observes a specific state.
class StateUiReaction {
  const StateUiReaction({
    required this.widget,
    required this.action,
    required this.line,
    required this.file,
  });

  final String widget;
  final String action;
  final int line;
  final String file;
}

/// Extracts up to 8 unique UI reactions per state class from widget ops.
Map<String, List<StateUiReaction>> extractStateReactions(SymbolIndex index) {
  final raw = <String, List<StateUiReaction>>{};

  for (final widget in index.widgets) {
    for (final owned in index.widgetOps[widget] ?? const <OwnedOp>[]) {
      final op = owned.op;
      final condition = op.condition ?? '';
      final on = op.callbackOn ?? '';
      for (final match in _stateIsPattern.allMatches(condition)) {
        final stateName = match.group(1)!;
        if (on.endsWith('.listener') &&
            op.name != 'read' &&
            op.name != 'of' &&
            op.name.isNotEmpty &&
            op.name[0] != '#' &&
            _isLowerAscii(op.name.codeUnitAt(0))) {
          final prefix = op.target == 'EasyLoading' ? '${op.target}.' : '';
          final statusArg = nonEmpty(op.namedStrings['status']);
          final suffix = statusArg != null
              ? '("$statusArg")'
              : nonEmpty(op.stringLiteral) != null
              ? '("${op.stringLiteral}")'
              : '(${takePrefix(op.positionalArgs.isNotEmpty ? op.positionalArgs.first : '', 44)})';
          raw
              .putIfAbsent(stateName, () => <StateUiReaction>[])
              .add(
                StateUiReaction(
                  widget: widget,
                  action: '$prefix${op.name}$suffix',
                  line: op.line,
                  file: owned.file,
                ),
              );
        } else if (on.endsWith('.builder') &&
            (index.widgets.contains(op.name) ||
                leafWidgets.contains(op.name))) {
          raw
              .putIfAbsent(stateName, () => <StateUiReaction>[])
              .add(
                StateUiReaction(
                  widget: widget,
                  action: 'shows ${op.name}',
                  line: op.line,
                  file: owned.file,
                ),
              );
        }
      }
    }
  }

  final deduped = <String, List<StateUiReaction>>{};
  for (final entry in raw.entries) {
    final seen = <(String, String)>{};
    final items = <StateUiReaction>[];
    // The prototype iterated a hash set of widgets before cutting to 8;
    // sort by source position so the kept entries are reproducible.
    final ordered = stableSort(entry.value, _compareReactionSites);
    for (final reaction in ordered) {
      if (seen.add((reaction.widget, reaction.action))) {
        items.add(reaction);
        if (items.length == 8) break;
      }
    }
    deduped[entry.key] = items;
  }

  return deduped;
}

int _compareReactionSites(StateUiReaction a, StateUiReaction b) {
  final byFile = a.file.compareTo(b.file);
  if (byFile != 0) return byFile;
  if (a.line != b.line) return a.line.compareTo(b.line);
  final byWidget = a.widget.compareTo(b.widget);
  if (byWidget != 0) return byWidget;
  return a.action.compareTo(b.action);
}

bool _isLowerAscii(int codeUnit) => codeUnit >= 0x61 && codeUnit <= 0x7A;

final RegExp _stateIsPattern = RegExp(r'state is (\w+)');
