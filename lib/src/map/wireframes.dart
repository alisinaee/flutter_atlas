/// Builds compact per-screen UI wireframe sketches by walking widget build ops
/// up to two levels into child widgets.
library;

import 'ir_types.dart';
import 'symbol_index.dart';

/// A single wireframe element pair `[kind, text]`.
class WireframeItem {
  const WireframeItem(this.kind, this.text);

  final String kind;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is WireframeItem && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);
}

/// Core Flutter leaf widgets recognized in wireframes and state reactions.
const Set<String> leafWidgets = {
  'Text',
  'TextField',
  'TextFormField',
  'Image.asset',
  'Image.network',
  'CachedNetworkImage',
  'AppBar',
  'ListView.builder',
  'GridView.builder',
  'GridView',
  'ElevatedButton',
  'TextButton',
  'OutlinedButton',
  'FilledButton',
  'IconButton',
  'FloatingActionButton',
  'Switch',
  'Checkbox',
  'RangeSlider',
  'Slider',
  'CircularProgressIndicator',
  'CarouselSlider',
  'DropdownButton',
  'SwitchListTile',
  'ListTile',
  'BottomNavigationBarItem',
  'PageView',
  'RadioListTile',
};

/// Generates up to 16 wireframe items for [screenWidget].
List<WireframeItem> buildWireframe({
  required SymbolIndex index,
  required Set<String> screenIds,
  required String screenWidget,
}) {
  return takeList(
    _walkWireframe(index, screenIds, screenWidget, 0, const {}),
    16,
  );
}

List<WireframeItem> _walkWireframe(
  SymbolIndex index,
  Set<String> screenIds,
  String widget,
  int depth,
  Set<String> seen,
) {
  final items = <WireframeItem>[];
  for (final owned in index.widgetOps[widget] ?? const <OwnedOp>[]) {
    final op = owned.op;
    final name = op.name;
    final ns = op.namedStrings;
    if (_skipConditionPattern.hasMatch(op.condition ?? '')) continue;

    if (leafWidgets.contains(name) || _controlSuffixPattern.hasMatch(name)) {
      if (name == 'Text') {
        final parents = op.enclosingWidgets.isNotEmpty
            ? op.enclosingWidgets
            : const [''];
        final recent = parents.length <= 2
            ? parents
            : parents.sublist(parents.length - 2);
        if (recent.any(_specialParentPattern.hasMatch)) {
          if (recent.any((p) => p.contains('AppBar'))) {
            items.add(
              WireframeItem('title', nonEmpty(op.stringLiteral) ?? '…'),
            );
          } else if (recent.any((p) => p.contains('Button'))) {
            items.add(
              WireframeItem('button', nonEmpty(op.stringLiteral) ?? '…'),
            );
          } else {
            items.add(WireframeItem('row', nonEmpty(op.stringLiteral) ?? '…'));
          }
          continue;
        }
        final fallbackArg = op.positionalArgs.isNotEmpty
            ? op.positionalArgs.first
            : '…';
        items.add(
          WireframeItem(
            'text',
            nonEmpty(op.stringLiteral) ?? '{${takePrefix(fallbackArg, 90)}}',
          ),
        );
      } else if (_inputWidgetPattern.hasMatch(name)) {
        final hint =
            nonEmpty(ns['hint']) ??
            nonEmpty(ns['hintText']) ??
            nonEmpty(ns['labelText']) ??
            'input';
        items.add(WireframeItem('input', hint));
      } else if (_formButtonPattern.hasMatch(name)) {
        items.add(
          WireframeItem('button', nonEmpty(ns['titleText']) ?? 'button'),
        );
      } else if (name.contains('Image')) {
        final img = nonEmpty(op.stringLiteral) ?? 'network image';
        items.add(WireframeItem('image', img.split('/').last));
      } else if (name.startsWith('ListView') || name.startsWith('GridView')) {
        items.add(WireframeItem('list', name));
      } else if (name == 'CarouselSlider') {
        items.add(const WireframeItem('image', 'carousel'));
      } else if (name.contains('Slider')) {
        items.add(const WireframeItem('slider', ''));
      } else if (name == 'Checkbox' ||
          name == 'Switch' ||
          name == 'SwitchListTile') {
        items.add(WireframeItem('check', ns['title'] ?? ''));
      } else if (name == 'IconButton') {
        items.add(WireframeItem('icon', ns['tooltip'] ?? ''));
      }
    } else if (index.widgets.contains(name) &&
        !screenIds.contains(name) &&
        !seen.contains(name) &&
        depth < 2) {
      if (nonEmpty(ns['title']) != null) {
        items.add(WireframeItem('row', ns['title']!));
        continue;
      }
      items.addAll(
        _walkWireframe(index, screenIds, name, depth + 1, {...seen, widget}),
      );
    } else if (index.widgets.contains(name) && nonEmpty(ns['title']) != null) {
      items.add(WireframeItem('row', ns['title']!));
    }
  }

  final deduped = <WireframeItem>[];
  for (final item in items) {
    final recentStart = deduped.length >= 2 ? deduped.length - 2 : 0;
    final recentWindow = deduped.sublist(recentStart);
    if (!recentWindow.contains(item)) {
      deduped.add(item);
    }
  }
  return deduped;
}

final RegExp _skipConditionPattern = RegExp(
  r'(Error|Fail|Loading|Empty|isEmpty)',
);
final RegExp _controlSuffixPattern = RegExp(
  r'(FormField|FormButton|Button|Checkbox)$',
);
final RegExp _specialParentPattern = RegExp(r'Button|AppBar|ListTile');
final RegExp _inputWidgetPattern = RegExp(r'TextField|TextForm|FormField$');
final RegExp _formButtonPattern = RegExp(r'FormButton$');
