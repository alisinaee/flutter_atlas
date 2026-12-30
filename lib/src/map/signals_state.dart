/// State kept in `signals`: signals at the top level are holders of their own,
/// and a class with signal fields is one holder.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../types/analysis.dart';
import 'sinks.dart';
import 'state_holders.dart';
import 'state_source.dart';

const _packages = ['signals', 'signals_flutter', 'signals_core'];
const _factories = {
  'signal', 'listSignal', 'setSignal', 'mapSignal', 'linkedSignal', //
  'futureSignal', 'streamSignal', 'asyncSignal',
};
const _types = {
  'Signal', 'FlutterSignal', 'ReadonlySignal', 'ListSignal', 'SetSignal', //
  'MapSignal', 'FutureSignal', 'StreamSignal', 'AsyncSignal', 'Computed',
};

/// What kind of signal [variable] is, or `null` when it is none.
String? signalKind(Project project, VariableInfo variable) {
  final value = variable.initializer;
  final unit = variable.unit;
  if (value is MethodInvocation &&
      value.realTarget == null &&
      project.fromPackage(value.methodName.name, unit, _packages)) {
    final name = value.methodName.name;
    if (_factories.contains(name)) return 'Signal';
    if (name == 'computed') return 'Computed signal';
    if (name == 'effect') return 'Signal effect';
  }
  final type = variable.type?.name;
  return type != null &&
          _types.contains(type) &&
          project.fromPackage(type, unit, _packages)
      ? (type == 'Computed' ? 'Computed signal' : 'Signal')
      : null;
}

/// The signals a class declares.
List<VariableInfo> signalFields(Project project, ClassInfo cls) => [
  for (final field in cls.fields.values)
    if (signalKind(project, field) != null) field,
];

/// Signals of the project as a source of state.
class SignalsSource extends StateSource {
  SignalsSource(this.analysis, this.classHolders);

  final Analysis analysis;

  /// Ids of the classes that are holders.
  final Set<String> classHolders;

  Project get project => analysis.project;

  @override
  late final List<LogicHolder> holders = [
    for (final list in project.variables.values)
      for (final variable in list)
        if (signalKind(project, variable) case final kind?)
          LogicHolder(
            name: project.idOf(variable.name, variable.unit),
            kind: kind,
            extendsOrFields: variable.type?.toString(),
            file: variable.unit.path,
            line: variable.unit.lineOf(variable.node),
          ),
  ];

  @override
  StateWrite? writeAt(AstNode node) {
    final write = valueWrite(node);
    if (write == null) return null;
    final found = _holderOf(write.target);
    if (found == null) return null;
    final (holder, field) = found;
    return StateWrite(
      holder,
      field == null ? 'value=' : '$field.value=',
      '${field ?? holder} = ${write.detail}',
    );
  }

  /// The holder of the signal [e], and the field when the holder is a class.
  (String, String?)? _holderOf(Expression e) {
    switch (e) {
      case SimpleIdentifier():
        final declaration = analysis.resolver.lookup(e.name, e);
        if (declaration is! FieldDeclarationRef) return null;
        return _variableHolder(declaration.variable);
      case PrefixedIdentifier(:final prefix, :final identifier):
        return _fieldHolder(prefix, identifier.name);
      case PropertyAccess(:final realTarget, :final propertyName):
        return _fieldHolder(realTarget, propertyName.name);
      default:
        return null;
    }
  }

  (String, String?)? _fieldHolder(Expression target, String name) {
    final type = analysis.resolver.typeOf(target)?.name;
    final field = type == null ? null : project.field(type, name);
    return field == null ? null : _variableHolder(field);
  }

  (String, String?)? _variableHolder(VariableInfo variable) {
    if (signalKind(project, variable) == null) return null;
    final owner = variable.owner;
    if (owner == null) {
      return (project.idOf(variable.name, variable.unit), null);
    }
    return classHolders.contains(owner.id) ? (owner.id, variable.name) : null;
  }

  @override
  late final Iterable<StateObserver> observers = [
    for (final call in analysis.calls.named('watch'))
      if (receiverOf(call) case final signal?)
        if (_holderOf(signal) case (final holder, _))
          if (project.enclosingClass(call.node) case final widget?)
            StateObserver(
              widget: widget.id,
              target: holder,
              kind: 'watch',
              line: call.line,
              file: call.unit.path,
            ),
  ];

  @override
  late final Map<(String, String), List<({int line, String detail})>>
  methodWrites = () {
    final writes = <(String, String), List<({int line, String detail})>>{};
    for (final cls in project.allClasses) {
      if (!classHolders.contains(cls.id)) continue;
      for (final method in cls.methods.values) {
        final found = _Nodes();
        method.body?.accept(found);
        for (final node in found.nodes) {
          final write = writeAt(node);
          if (write?.holder != cls.id) continue;
          (writes[(cls.id, method.name)] ??= []).add((
            line: project.lineOf(node),
            detail: write!.detail,
          ));
        }
      }
    }
    return writes;
  }();
}

class _Nodes extends RecursiveAstVisitor<void> {
  final List<AstNode> nodes = [];

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    nodes.add(node);
    super.visitAssignmentExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    nodes.add(node);
    super.visitPostfixExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    nodes.add(node);
    super.visitPrefixExpression(node);
  }
}
