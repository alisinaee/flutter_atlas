/// State that a `HookWidget` keeps with `useState` and `useReducer`, one
/// holder per hook, named `Widget.variable`.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../types/analysis.dart';
import 'state_holders.dart';
import 'state_source.dart';

const _packages = ['flutter_hooks', 'hooks_riverpod'];
const _widgets = {
  'HookWidget',
  'StatefulHookWidget',
  'HookConsumerWidget',
  'StatefulHookConsumerWidget',
};

/// One `final x = useState(..)`.
typedef _Hook = ({ClassInfo widget, VariableDeclaration variable, String kind});

/// Hook state of the project as a source of state.
class HooksSource extends StateSource {
  HooksSource(this.analysis);

  final Analysis analysis;

  Project get project => analysis.project;

  late final List<_Hook> _hooks = [
    for (final cls in project.allClasses)
      if (project.supertypes(cls.name).any(_widgets.contains)) ..._hooksOf(cls),
  ];

  Iterable<_Hook> _hooksOf(ClassInfo cls) {
    final found = _Variables();
    cls.node.accept(found);
    return [
      for (final variable in found.variables)
        if (_hookKind(variable.initializer, cls.unit) case final kind?)
          (widget: cls, variable: variable, kind: kind),
    ];
  }

  String? _hookKind(Expression? value, SourceUnit unit) {
    if (value is! MethodInvocation || value.realTarget != null) return null;
    final name = value.methodName.name;
    final known = name == 'useState' || name == 'useReducer';
    return known && project.fromPackage(name, unit, _packages) ? name : null;
  }

  String _id(_Hook hook) => '${hook.widget.id}.${hook.variable.name.lexeme}';

  @override
  late final List<LogicHolder> holders = [
    for (final hook in _hooks)
      LogicHolder(
        name: _id(hook),
        kind: hook.kind,
        extendsOrFields: hook.widget.name,
        file: hook.widget.unit.path,
        line: hook.widget.unit.lineOf(hook.variable),
      ),
  ];

  @override
  StateWrite? writeAt(AstNode node) {
    final write = valueWrite(node);
    if (write != null) {
      final hook = _named(write.target, 'useState');
      return hook == null
          ? null
          : StateWrite(
              _id(hook),
              'value=',
              '${hook.variable.name.lexeme} = ${write.detail}',
            );
    }
    if (node is! MethodInvocation || node.methodName.name != 'dispatch') {
      return null;
    }
    final target = node.realTarget;
    final hook = target == null ? null : _named(target, 'useReducer');
    final action = node.argumentList.arguments.firstOrNull?.argumentExpression;
    return hook == null || action == null
        ? null
        : StateWrite(
            _id(hook),
            'dispatch',
            node.toSource(),
            event: actionName(analysis, action),
          );
  }

  /// The hook of the given [kind] that the local variable [e] holds.
  _Hook? _named(Expression e, String kind) {
    if (e is! SimpleIdentifier) return null;
    final declaration = analysis.resolver.lookup(e.name, e);
    if (declaration is! LocalDeclaration) return null;
    return _hooks
        .where(
          (hook) =>
              hook.kind == kind &&
              declaration.values.contains(hook.variable.initializer),
        )
        .firstOrNull;
  }

  @override
  Iterable<StateObserver> get observers => [
    for (final hook in _hooks)
      StateObserver(
        widget: hook.widget.id,
        target: _id(hook),
        kind: hook.kind,
        line: hook.widget.unit.lineOf(hook.variable),
        file: hook.widget.unit.path,
      ),
  ];
}

class _Variables extends RecursiveAstVisitor<void> {
  final List<VariableDeclaration> variables = [];

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    variables.add(node);
    super.visitVariableDeclaration(node);
  }
}
