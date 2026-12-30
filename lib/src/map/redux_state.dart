/// Redux: each `Store<T>` is a holder, its reducers are its methods, a
/// `dispatch(action)` is a trigger and `StoreConnector` watches the store.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../types/analysis.dart';
import 'state_holders.dart';
import 'state_source.dart';

const _packages = ['redux', 'flutter_redux'];

/// A reducer function, with the action it is registered for.
typedef _Reducer = ({FunctionInfo function, String? action});

/// The Redux stores of the project as a source of state.
class ReduxSource extends StateSource {
  ReduxSource(this.analysis);

  final Analysis analysis;

  Project get project => analysis.project;

  /// Store holders by name, such as `Store<AppState>`.
  late final Map<String, LogicHolder> _stores = {
    for (final call in analysis.calls.constructionsOf('Store'))
      if (_fromRedux('Store', call.node))
        if (_stateOfConstruction(call) case final state?)
          'Store<$state>': _holder(call, state),
  };

  @override
  Iterable<LogicHolder> get holders => _stores.values;

  bool _fromRedux(String name, AstNode at) =>
      project.fromPackage(name, project.unitOf(at), _packages);

  String? _stateOfConstruction(Call call) {
    final initial = call.named('initialState');
    return call.typeArguments?.arguments.firstOrNull?.toSource() ??
        analysis.resolver.typeOf(initial)?.name;
  }

  LogicHolder _holder(Call call, String state) {
    final reducers = <_Reducer>[];
    _addReducers(call.at(0), null, reducers, {});
    final actions = <String, String>{};
    for (final reducer in reducers) {
      final handled = reducer.action == null
          ? _testedActions(reducer.function)
          : [reducer.action!];
      for (final action in handled) {
        actions.putIfAbsent(action, () => reducer.function.name);
      }
    }
    return LogicHolder(
      name: 'Store<$state>',
      kind: 'Redux store',
      extendsOrFields: null,
      file: call.unit.path,
      line: call.line,
      methods: [
        for (final function in {for (final r in reducers) r.function})
          LogicMethod(
            name: function.name,
            line: function.unit.lineOf(function.node),
            emits: const [],
            notifyCount: 0,
          ),
      ],
      events: [
        for (final MapEntry(key: event, value: handler) in actions.entries)
          BlocEventHandler(event: event, handler: handler),
      ],
      states: [state],
    );
  }

  /// The functions behind [e]: a reducer, `combineReducers([..])`, or
  /// `TypedReducer<State, Action>(reducer)`.
  void _addReducers(
    Expression? e,
    String? action,
    List<_Reducer> into,
    Set<Expression> seen,
  ) {
    if (e == null || !seen.add(e)) return;
    if (e is SimpleIdentifier) {
      switch (analysis.resolver.lookup(e.name, e)) {
        case FunctionRef(:final function):
          into.add((function: function, action: action));
        case FieldDeclarationRef(:final variable):
          _addReducers(variable.initializer, action, into, seen);
        default:
      }
      return;
    }
    if (e is ListLiteral) {
      for (final element in e.elements.whereType<Expression>()) {
        _addReducers(element, action, into, seen);
      }
      return;
    }
    if (e is PropertyAccess && e.propertyName.name == 'call') {
      _addReducers(e.realTarget, action, into, seen);
      return;
    }
    final call = analysis.calls.callAt(e);
    if (call == null) return;
    final handled = call.constructed == 'TypedReducer'
        ? call.typeArguments?.arguments.lastOrNull?.toSource()
        : action;
    // `TypedReducer<S, A>(fn)` and `combineReducers<S>([..])`.
    _addReducers(call.at(0), handled, into, seen);
  }

  /// The actions a reducer checks for with `action is X`.
  List<String> _testedActions(FunctionInfo reducer) {
    final finder = _TypeTests(
      reducer.parameters?.parameters.lastOrNull?.name?.lexeme,
    );
    reducer.body?.accept(finder);
    return finder.types;
  }

  @override
  StateWrite? writeAt(AstNode node) {
    if (node is! MethodInvocation || node.methodName.name != 'dispatch') {
      return null;
    }
    final target = node.realTarget;
    final action = node.argumentList.arguments.firstOrNull?.argumentExpression;
    if (target == null || action == null) return null;
    final holder = 'Store<${_stateOf(target, {})}>';
    return _stores.containsKey(holder)
        ? StateWrite(
            holder,
            'dispatch',
            node.toSource(),
            event: actionName(analysis, action),
          )
        : null;
  }

  /// `T` when [e] is a `Store<T>`.
  String? _stateOf(Expression e, Set<Expression> seen) {
    if (!seen.add(e)) return null;
    final call = analysis.calls.callAt(e);
    if (call != null) {
      if (call.constructed == 'Store') return _stateOfConstruction(call);
      final provided =
          call.name == 'of' &&
              call.target?.toSource() == 'StoreProvider' &&
              _fromRedux('StoreProvider', e) ||
          call.constructed == 'StoreProvider' && call.name == 'of';
      return provided
          ? call.typeArguments?.arguments.firstOrNull?.toSource()
          : null;
    }
    if (e is SimpleIdentifier) {
      switch (analysis.resolver.lookup(e.name, e)) {
        case LocalDeclaration(:final type, :final values):
          return _declared(type, e) ??
              values.map((v) => _stateOf(v, seen)).nonNulls.firstOrNull;
        case ParameterDeclaration(:final parameter, :final function):
          return _declared(analysis.resolver.parameterType(parameter), e) ??
              _connected(function);
        case FieldDeclarationRef(:final variable):
          final value = variable.initializer;
          return _declared(variable.type, e) ??
              (value == null ? null : _stateOf(value, seen));
        default:
          return null;
      }
    }
    return _declared(analysis.resolver.typeOf(e), e);
  }

  String? _declared(TypeRef? type, AstNode at) =>
      type?.name == 'Store' && type!.args.isNotEmpty && _fromRedux('Store', at)
      ? type.args.first.toString()
      : null;

  /// The state of the `converter: (store) => ..` that [closure] is.
  String? _connected(AstNode closure) {
    final argument = closure.parent;
    final widget = argument is NamedArgument ? argument.parent?.parent : null;
    if (widget is! Expression) return null;
    final call = analysis.calls.callAt(widget);
    return call != null && _connectors.contains(call.constructed)
        ? call.typeArguments?.arguments.firstOrNull?.toSource()
        : null;
  }

  static const _connectors = {'StoreConnector', 'StoreBuilder'};

  @override
  Iterable<StateObserver> get observers => [
    for (final connector in _connectors)
      for (final call in analysis.calls.constructionsOf(connector))
        if (call.typeArguments?.arguments.firstOrNull?.toSource()
            case final state?)
          if (_stores.containsKey('Store<$state>'))
            if (project.enclosingClass(call.node) case final widget?)
              StateObserver(
                widget: widget.id,
                target: 'Store<$state>',
                kind: connector,
                line: call.line,
                file: call.unit.path,
              ),
  ];
}

class _TypeTests extends RecursiveAstVisitor<void> {
  _TypeTests(this.parameter);

  /// The reducer's action parameter.
  final String? parameter;
  final List<String> types = [];

  @override
  void visitIsExpression(IsExpression node) {
    if (node.expression.toSource() == parameter && node.notOperator == null) {
      types.add(node.type.toSource());
    }
    super.visitIsExpression(node);
  }
}
