/// Extracts UI overlays: dialogs, bottom sheets, action sheets, pickers,
/// context/popup menus, and snackbars/toasts.
library;

import '../types/analysis.dart';
import 'dialog_helpers.dart';
import 'ir_types.dart';
import 'page_openers.dart';
import 'state_holders.dart';
import 'symbol_index.dart';

/// A single overlay call site recorded globally in `ovl`.
class OverlayCall {
  const OverlayCall({
    required this.kind,
    required this.name,
    required this.text,
    required this.widget,
    required this.file,
    required this.line,
    this.by = const [],
    this.owner = '',
  });

  /// The callers of the helper this entry is written in.
  final List<OverlayUse> by;

  /// The class the entry is written in, as a map id.
  final String owner;

  final String kind;
  final String name;
  final String? text;
  final String widget;
  final String file;
  final int line;
}

/// A place that reaches an overlay through a helper. [owner] is the map id of
/// the class it is written in.
typedef OverlayUse = ({
  String file,
  int line,
  String cls,
  String owner,
  String? text,
});

/// An overlay call associated with a widget and its owning screens.
class WidgetOverlay {
  const WidgetOverlay({
    required this.widget,
    required this.inScreens,
    required this.kind,
    required this.targetWidget,
    required this.line,
    required this.file,
    required this.label,
  });

  final String widget;
  final List<String> inScreens;
  final String kind;
  final String? targetWidget;
  final int line;
  final String file;
  final String? label;
}

/// Combined overlay extraction results.
class OverlayAnalysis {
  const OverlayAnalysis({
    required this.allOverlays,
    required this.widgetOverlays,
  });

  final List<OverlayCall> allOverlays;
  final List<WidgetOverlay> widgetOverlays;
}

/// Scans all operations and widgets for overlays (dialogs, sheets, menus,
/// pickers, and toast/snackbar messages).
OverlayAnalysis analyzeOverlays({
  required SymbolIndex index,
  required Analysis analysis,
  required Set<String> pushHelpers,
  required Map<String, List<String>> widgetOwners,
  List<Popup> popups = const [],
}) {
  final dedupAll = <(String, int, String), OverlayCall>{};
  final helpers = findDialogHelpers(
    analysis,
    (name, target) => _classifyOverlay(name, target, const {}),
  );

  final modalKinds = _popupKinds(analysis);
  for (final item in index.allOps) {
    final op = item.op;
    final target = op.target ?? '';
    var kind = _classifyOverlay(op.name, target, pushHelpers);
    if (op.name == 'showCupertinoModalPopup') {
      kind = modalKinds[(item.cls.file, op.line)] ?? kind;
    }
    if (kind == null || helpers.hidden.contains((item.cls.file, op.line))) {
      continue;
    }

    final firstNamedStr = op.namedStrings.isNotEmpty
        ? op.namedStrings.values.first
        : null;
    final displayName =
        (_toastClassPattern.hasMatch(target) ? '$target.' : '') + op.name;
    final call = OverlayCall(
      owner: item.cls.name,
      by: [
        for (final use
            in helpers.by[(item.cls.file, op.line)] ?? const <HelperCall>[])
          _use(analysis, index, use),
      ],
      kind: kind,
      name: displayName,
      text: nonEmpty(op.stringLiteral) ?? firstNamedStr,
      widget: index.ownerWidget(item.cls.name).replaceAll('var:', ''),
      file: item.cls.file,
      line: op.line,
    );
    dedupAll.putIfAbsent((call.file, call.line, call.kind), () => call);
  }

  for (final MapEntry(key: place, value: message) in helpers.messages.entries) {
    final callers = helpers.by[place];
    if (callers == null ||
        dedupAll.containsKey((place.$1, place.$2, 'message'))) {
      continue;
    }
    final cls = analysis.project.enclosingClass(message.at);
    final widget = cls == null ? message.name : index.ownerWidget(cls.id);
    dedupAll[(place.$1, place.$2, 'message')] = OverlayCall(
      kind: 'message',
      name: message.name,
      text: null,
      widget: widget,
      owner: cls?.id ?? widget,
      by: [for (final use in callers) _use(analysis, index, use)],
      file: place.$1,
      line: place.$2,
    );
  }
  final widgetOverlays = <WidgetOverlay>[];
  for (final use in [...helpers.uses, ...popups]) {
    final file = analysis.project.unitOf(use.at).path;
    final line = analysis.project.lineOf(use.at);
    final cls = analysis.project.enclosingClass(use.at);
    final widget = cls == null
        ? analysis.project.enclosingFunction(use.at)?.name ?? use.name
        : index.ownerWidget(cls.id);
    dedupAll.putIfAbsent(
      (file, line, use.kind),
      () => OverlayCall(
        kind: use.kind,
        name: use.name,
        owner: cls?.id ?? widget,
        text: null,
        widget: widget,
        file: file,
        line: line,
      ),
    );
    if (_dialogOverlayPattern.hasMatch(use.name) ||
        popupKind(use.name) != null) {
      widgetOverlays.add(
        WidgetOverlay(
          widget: widget,
          inScreens: takeList(widgetOwners[widget] ?? const <String>[], 4),
          kind: use.name,
          targetWidget: null,
          line: line,
          file: file,
          label: null,
        ),
      );
    }
  }
  final widgetsAndHelpers = <String>[
    ...index.widgets,
    ...index.helperFunctions.keys,
  ];
  for (final widget in widgetsAndHelpers) {
    final ops = index.widgetOps[widget] ?? const <OwnedOp>[];
    for (final owned in ops) {
      final op = owned.op;
      if (helpers.hidden.contains((owned.file, op.line))) continue;
      if (_dialogOverlayPattern.hasMatch(op.name) &&
          !(op.target ?? '').startsWith('EasyL')) {
        String? targetWidget;
        for (final x in ops) {
          if (x.op.line >= op.line &&
              x.op.line < op.line + 14 &&
              index.widgets.contains(x.op.name) &&
              (x.op.callbackOn ?? '').startsWith(op.name)) {
            targetWidget = x.op.name;
            break;
          }
        }
        widgetOverlays.add(
          WidgetOverlay(
            widget: widget,
            inScreens: takeList(widgetOwners[widget] ?? const <String>[], 4),
            kind: op.name,
            targetWidget: targetWidget,
            line: op.line,
            file: owned.file,
            label: findButtonLabel(index, widget, op.line, op.callbackOn),
          ),
        );
      }
    }
  }

  return OverlayAnalysis(
    allOverlays: dedupAll.values.toList(),
    widgetOverlays: widgetOverlays,
  );
}

final RegExp _cupertinoPicker = RegExp(r'\bCupertino\w*Picker\b');

/// What each `showCupertinoModalPopup` shows, when its arguments say.
Map<Place, String> _popupKinds(Analysis analysis) {
  final kinds = <Place, String>{};
  for (final call in analysis.calls.named('showCupertinoModalPopup')) {
    final source = call.node.toSource();
    final kind = source.contains('CupertinoActionSheet')
        ? 'sheet'
        : _cupertinoPicker.hasMatch(source)
        ? 'picker'
        : null;
    if (kind == null) continue;
    final project = analysis.project;
    kinds[(project.unitOf(call.node).path, project.lineOf(call.node))] = kind;
  }
  return kinds;
}

OverlayUse _use(Analysis analysis, SymbolIndex index, HelperCall use) {
  final cls = analysis.project.enclosingClass(use.at);
  final function = analysis.project.enclosingFunction(use.at)?.name ?? '';
  return (
    file: use.file,
    line: use.line,
    cls: cls == null ? function : cls.name,
    owner: cls?.id ?? function,
    text: use.text,
  );
}

String? _classifyOverlay(
  String opName,
  String target,
  Set<String> pushHelpers,
) {
  if (pushHelpers.contains(opName)) return null;

  final isToastMessage =
      (_toastClassPattern.hasMatch(target) &&
          _showOrSnackbarPattern.hasMatch(opName)) ||
      (opName == 'show' && _snackOrToastPattern.hasMatch(target)) ||
      opName == 'Flushbar' ||
      (_snackbarEndPattern.hasMatch(opName) && opName.startsWith('show'));
  if (isToastMessage) return 'message';

  if (_menuWidgetPattern.hasMatch(opName) ||
      _showMenuPattern.hasMatch(opName)) {
    return 'menu';
  }
  if (_showSheetPattern.hasMatch(opName)) return 'sheet';
  if (_showPickerPattern.hasMatch(opName)) return 'picker';
  if (_dialogOverlayPattern.hasMatch(opName) || opName == 'AboutListTile') {
    return 'dialog';
  }
  return null;
}

final RegExp _dialogOverlayPattern = RegExp(
  r'^(show\w*(Dialog|Sheet|ActionSheet|Modal|Popup|Picker|SnackBar|Snackbar|Menu)\w*|showGeneralDialog)$',
);
final RegExp _toastClassPattern = RegExp(
  r'^(EasyLoading|Fluttertoast|BotToast|SmartDialog|Get)$',
);
final RegExp _menuWidgetPattern = RegExp(
  r'^(ContextMenu\w*Button|PopupMenuButton|MenuAnchor|CupertinoContextMenu|'
  r'DropdownMenu|DropdownButton|DropdownButtonFormField|'
  r'DropdownMenuFormField)(\.\w+)?$',
);
final RegExp _showOrSnackbarPattern = RegExp(r'^(show|snackbar)');
final RegExp _snackOrToastPattern = RegExp(
  r'snack|toast|flushbar',
  caseSensitive: false,
);
final RegExp _snackbarEndPattern = RegExp(r'snackbar$', caseSensitive: false);
final RegExp _showMenuPattern = RegExp(r'^show.*Menu$');
final RegExp _showSheetPattern = RegExp(r'^show.*Sheet');
final RegExp _showPickerPattern = RegExp(r'^show.*Picker');
