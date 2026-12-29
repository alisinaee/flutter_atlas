/// Evaluates string expressions from syntax: constants, interpolation, static
/// and enum members, getters, `Uri` builders and functions that return a
/// string. Parts that are only known at run time are kept as `{name}` holes.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'calls.dart';
import 'project.dart';
import 'resolver.dart';

/// Which call bound the parameters of which function.
class Env {
  const Env([this.bindings = const {}]);

  /// Function declaration node to the call that runs it.
  final Map<AstNode, Call> bindings;

  Env bind(AstNode function, Call call) => Env({...bindings, function: call});

  /// The argument passed for [parameter] of [function]. The record's `bound`
  /// is false when no call is bound for the function.
  ({bool bound, Expression? argument}) argument(
    FormalParameter parameter,
    AstNode function,
  ) {
    final call = bindings[function];
    if (call == null) return (bound: false, argument: null);
    final name = parameter.name?.lexeme ?? '';
    if (parameter.isNamed) return (bound: true, argument: call.named(name));
    final list = (parameter.parent is FormalParameterList
        ? parameter.parent! as FormalParameterList
        : null);
    if (list == null) return (bound: true, argument: null);
    var position = 0;
    for (final p in list.parameters) {
      if (identical(p, parameter)) break;
      if (!p.isNamed) position++;
    }
    return (bound: true, argument: call.at(position));
  }
}

/// A string value that may contain run-time holes.
class Text {
  const Text(this.text, {this.literal = '', this.needs = const {}});

  /// A fixed string.
  const Text.fixed(String value) : this(value, literal: value);

  /// A part known only at run time, shown as `{label}`.
  Text.hole(String label, {Set<AstNode> needs = const {}})
      : this('{$label}', needs: needs);

  final String text;

  /// Only the characters written in the source.
  final String literal;

  /// Functions whose unbound parameters the value depends on.
  final Set<AstNode> needs;

  Text operator +(Text other) => Text(
        text + other.text,
        literal: literal + other.literal,
        needs: needs.isEmpty
            ? other.needs
            : other.needs.isEmpty
                ? needs
                : {...needs, ...other.needs},
      );

  static final RegExp _origin = RegExp(r'^\w+://[^/?]*');
  static final RegExp _letter = RegExp('[A-Za-z0-9]');

  /// Whether the source spells out a meaningful part, beyond a scheme, a host
  /// and separators.
  bool get significant => literal.replaceFirst(_origin, '').contains(_letter);

  /// Whether nothing of the value is known.
  bool get isUnknown => literal.isEmpty;
}

/// Evaluates expressions to [Text] alternatives.
class Evaluator {
  Evaluator(this.project, this.resolver, this.index);

  final Project project;
  final Resolver resolver;
  final CallIndex index;

  static const int _maxDepth = 14;
  static const int _maxAlternatives = 6;

  /// The most informative value of [expression].
  Text text(Expression expression, [Env env = const Env()]) =>
      texts(expression, env).first;

  /// Every value [expression] can take, most informative first. Never empty.
  List<Text> texts(Expression expression, [Env env = const Env()]) {
    final all = _eval(expression, env, 0);
    if (all.length > 1) {
      // Stable: fixed text first, pure holes last.
      return [
        ...all.where((t) => !t.isUnknown),
        ...all.where((t) => t.isUnknown),
      ];
    }
    return all;
  }

  List<Text> _hole(Expression e, [Set<AstNode> needs = const {}]) {
    final source = e.toSource();
    final label = source.length > 60 ? '${source.substring(0, 60)}…' : source;
    return [Text.hole(label, needs: needs)];
  }

  List<Text> _join(List<Text> a, List<Text> b) => [
        for (final x in a)
          for (final y in b) x + y,
      ].take(_maxAlternatives).toList();

  List<Text> _eval(Expression e, Env env, int depth) {
    if (depth > _maxDepth) return _hole(e);
    List<Text> next(Expression x, [Env? inner]) =>
        _eval(x, inner ?? env, depth + 1);
    switch (e) {
      case SimpleStringLiteral():
        return [Text.fixed(e.value)];
      case AdjacentStrings():
        var result = [const Text.fixed('')];
        for (final part in e.strings) {
          result = _join(result, next(part));
        }
        return result;
      case StringInterpolation():
        var result = [const Text.fixed('')];
        for (final part in e.elements) {
          result = _join(
            result,
            part is InterpolationString
                ? [Text.fixed(part.value)]
                : next((part as InterpolationExpression).expression),
          );
        }
        return result;
      case BooleanLiteral():
        return [Text.fixed('${e.value}')];
      case IntegerLiteral():
        return [Text.fixed(e.literal.lexeme)];
      case ParenthesizedExpression():
        return next(e.expression);
      case PostfixExpression():
        return next(e.operand);
      case AsExpression():
        return next(e.expression);
      case AwaitExpression():
        return next(e.expression);
      case CascadeExpression():
        return next(e.target);
      case AssignmentExpression():
        return next(e.rightHandSide);
      case ConditionalExpression():
        return [...next(e.thenExpression), ...next(e.elseExpression)]
            .take(_maxAlternatives)
            .toList();
      case SwitchExpression():
        return [
          for (final c in e.cases) ...next(c.expression),
        ].take(_maxAlternatives).toList();
      case BinaryExpression():
        if (e.operator.lexeme == '+') {
          return _join(next(e.leftOperand), next(e.rightOperand));
        }
        if (e.operator.lexeme == '??') {
          final left = next(e.leftOperand);
          if (left.any((t) => !t.isUnknown)) return left;
          final right = next(e.rightOperand);
          return right.any((t) => !t.isUnknown) ? right : left;
        }
        return _hole(e);
      case SimpleIdentifier():
        return _name(e, env, depth);
      case PrefixedIdentifier():
        return _member(e, e.prefix, e.identifier.name, env, depth);
      case PropertyAccess():
        return _member(e, e.realTarget, e.propertyName.name, env, depth);
      case MethodInvocation() || InstanceCreationExpression():
        return _call(e, env, depth);
      default:
        return _hole(e);
    }
  }

  List<Text> _name(SimpleIdentifier e, Env env, int depth) {
    final declaration = resolver.lookup(e.name, e);
    switch (declaration) {
      case LocalDeclaration():
        final built = _appendedLocal(e, declaration, env, depth);
        if (built != null) return [built];
        final values = [
          for (final v in declaration.values)
            if (!identical(v, e) && !_within(e, v))
              ..._eval(v, env, depth + 1),
        ];
        if (values.isEmpty) return _hole(e);
        return values.take(_maxAlternatives).toList();
      case ParameterDeclaration():
        return _parameter(e, declaration, env, depth);
      case FieldDeclarationRef():
        return _variable(e, declaration.variable, env, depth);
      case FunctionRef():
        if (!declaration.function.isGetter) return _hole(e);
        return returns(declaration.function, env, depth + 1) ?? _hole(e);
      case ClassRef() || null:
        return _hole(e);
    }
  }

  /// A local grown with `+=`: its value is the assignments applied in order,
  /// skipping those whose condition is known to be false.
  Text? _appendedLocal(
    SimpleIdentifier use,
    LocalDeclaration declaration,
    Env env,
    int depth,
  ) {
    final body = use.thisOrAncestorOfType<FunctionBody>();
    if (body == null || declaration.values.isEmpty) return null;
    final assignments = assignmentsTo(use.name, body, use.offset);
    if (!assignments.any((a) => a.operator.lexeme == '+=')) return null;
    final first = declaration.values.first;
    final initial = first.parent is VariableDeclaration
        ? _eval(first, env, depth + 1).first
        : const Text.fixed('');
    return apply(assignments, initial, env, depth);
  }

  /// The assignments to [target] written in [body] before [offset].
  List<AssignmentExpression> assignmentsTo(
    String target,
    FunctionBody body,
    int offset,
  ) {
    final found = _assignments[body] ??= _collectAssignments(body);
    return [
      for (final a in found[target] ?? const <AssignmentExpression>[])
        if (a.end <= offset) a,
    ];
  }

  final Map<FunctionBody, Map<String, List<AssignmentExpression>>> _assignments =
      {};

  static Map<String, List<AssignmentExpression>> _collectAssignments(
    FunctionBody body,
  ) {
    final collector = _Assignments();
    body.accept(collector);
    return collector.found;
  }

  /// [value] after running [assignments] on it.
  Text apply(
    List<AssignmentExpression> assignments,
    Text value,
    Env env, [
    int depth = 0,
  ]) {
    var current = value;
    for (final a in assignments) {
      if (!_runs(a, env, current, depth)) continue;
      final right = _eval(a.rightHandSide, env, depth + 1).first;
      current = a.operator.lexeme == '+=' ? current + right : right;
    }
    return current;
  }

  /// Whether no surrounding `if` is known to skip [a].
  bool _runs(AssignmentExpression a, Env env, Text current, int depth) {
    final target = a.leftHandSide.toSource();
    AstNode node = a;
    while (node.parent != null && node.parent is! FunctionBody) {
      final parent = node.parent!;
      if (parent is IfStatement && parent.expression != node) {
        final truth = _truth(parent.expression, env, target, current, depth);
        final inElse = identical(parent.elseStatement, node);
        if (truth == inElse && truth != null) return false;
      }
      node = parent;
    }
    return true;
  }

  /// The value of a condition, or `null` when only run time knows.
  bool? _truth(
    Expression e,
    Env env,
    String target,
    Text current,
    int depth,
  ) {
    bool? of(Expression x) => _truth(x, env, target, current, depth);
    if (e is ParenthesizedExpression) return of(e.expression);
    if (e is PrefixExpression && e.operator.lexeme == '!') {
      final inner = of(e.operand);
      return inner == null ? null : !inner;
    }
    if (e is BinaryExpression) {
      final operator = e.operator.lexeme;
      if (operator == '&&' || operator == '||') {
        final left = of(e.leftOperand);
        final right = of(e.rightOperand);
        final decides = operator == '||';
        if (left == decides || right == decides) return decides;
        return left == null || right == null ? null : !decides;
      }
      if (e.rightOperand is NullLiteral) {
        final isNull = _isNull(e.leftOperand, env);
        if (isNull == null) return null;
        return operator == '!=' ? !isNull : isNull;
      }
      return null;
    }
    if (e is MethodInvocation &&
        (e.methodName.name == 'endsWith' ||
            e.methodName.name == 'startsWith')) {
      final on = e.realTarget;
      final argument = e.argumentList.arguments.firstOrNull;
      final part = argument?.argumentExpression;
      if (on == null || part is! SimpleStringLiteral) return null;
      final text = on.toSource() == target
          ? current
          : _eval(on, env, depth + 1).first;
      final atEnd = e.methodName.name == 'endsWith';
      final value = text.text;
      if (value.isEmpty || (atEnd ? value.endsWith('}') : value[0] == '{')) {
        return null;
      }
      return atEnd ? value.endsWith(part.value) : value.startsWith(part.value);
    }
    final value = _eval(e, env, depth + 1).first.text;
    return value == 'true'
        ? true
        : value == 'false'
            ? false
            : null;
  }

  /// Whether the parameter [e] names was left out of the bound call.
  bool? _isNull(Expression e, Env env) {
    if (e is! SimpleIdentifier) return null;
    final declaration = resolver.lookup(e.name, e);
    if (declaration is! ParameterDeclaration) return null;
    final found = env.argument(declaration.parameter, declaration.function);
    if (!found.bound) return null;
    final argument = found.argument;
    if (argument == null) {
      return declaration.parameter.defaultClause == null;
    }
    if (argument is NullLiteral) return true;
    return argument is Literal ? false : null;
  }

  static bool _within(AstNode node, AstNode ancestor) =>
      node.offset >= ancestor.offset && node.end <= ancestor.end;

  List<Text> _parameter(
    Expression e,
    ParameterDeclaration declaration,
    Env env,
    int depth,
  ) {
    final found = env.argument(declaration.parameter, declaration.function);
    if (found.argument != null) {
      return _eval(found.argument!, env, depth + 1);
    }
    final fallback = declaration.parameter.defaultClause?.value;
    if (found.bound) {
      return fallback == null ? _hole(e) : _eval(fallback, env, depth + 1);
    }
    return _hole(
      e,
      project.functionAt(declaration.function) == null
          ? const {}
          : {declaration.function},
    );
  }

  /// A field: a constant, or a value a constructor gives it.
  List<Text> _variable(
    Expression e,
    VariableInfo variable,
    Env env,
    int depth,
  ) {
    final init = variable.initializer;
    if (init != null) return _eval(init, env, depth + 1);
    final owner = variable.owner;
    if (owner == null) return _hole(e);
    for (final ctor in owner.constructors.values) {
      for (final parameter in ctor.parameters?.parameters ??
          <FormalParameter>[]) {
        if (parameter is FieldFormalParameter &&
            parameter.name.lexeme == variable.name) {
          return _parameter(
            e,
            ParameterDeclaration(parameter, ctor.node),
            env,
            depth,
          );
        }
      }
      final node = ctor.node;
      if (node is! ConstructorDeclaration) continue;
      for (final initializer in node.initializers) {
        if (initializer is ConstructorFieldInitializer &&
            initializer.fieldName.name == variable.name) {
          return _eval(initializer.expression, env, depth + 1);
        }
      }
    }
    return _hole(e);
  }

  static const Set<String> _passThroughMembers = {'value', 'path', 'rawValue'};

  List<Text> _member(
    Expression whole,
    Expression target,
    String name,
    Env env,
    int depth,
  ) {
    // `EnumType.constant.member`
    final constant = _enumConstant(target);
    if (constant != null) {
      return _constantMember(whole, constant.$1, constant.$2, name, env, depth);
    }
    if (target is SimpleIdentifier) {
      final cls = project.classNamed(target.name, project.unitOf(target));
      if (cls != null && resolver.lookup(target.name, target) is ClassRef) {
        if (cls.constants.containsKey(name)) return [Text.fixed(name)];
        final field = cls.fields[name];
        if (field != null) return _variable(whole, field, env, depth);
        final getter = cls.methods[name];
        if (getter != null && getter.isGetter) {
          return returns(getter, env, depth + 1) ?? _hole(whole);
        }
        return _hole(whole);
      }
      // `widget.field` inside a State class.
      if (target.name == 'widget') {
        final state = project.enclosingClass(target);
        final widget = state?.superclass?.args.firstOrNull?.name;
        final field = widget == null ? null : project.field(widget, name);
        if (field != null) return _variable(whole, field, env, depth);
      }
    }
    if (target is ThisExpression) {
      final cls = project.enclosingClass(target);
      final field = cls == null ? null : project.field(cls.name, name);
      if (field != null) return _variable(whole, field, env, depth);
    }
    final type = resolver.typeOf(target)?.name;
    // `Uri.parse(x).path` is the path part of x.
    if (type == 'Uri' && name == 'path') {
      return [
        for (final uri in _eval(target, env, depth + 1))
          uri.literal.contains('?') ? Text.fixed(uri.text.split('?').first) : uri,
      ];
    }
    if (type != null) {
      // A member of an enum value held in a variable.
      final cls = project.classNamed(type, project.unitOf(target));
      if (cls != null && cls.isEnum) {
        final held = _eval(target, env, depth + 1).first.literal;
        if (cls.constants.containsKey(held)) {
          final values =
              _constantMember(whole, cls, held, name, env, depth);
          if (!values.first.isUnknown) return values;
        }
      }
      final field = project.field(type, name);
      if (field?.initializer != null) {
        return _variable(whole, field!, env, depth);
      }
      final getter = project.method(type, name);
      if (getter != null && getter.isGetter) {
        return returns(getter, env, depth + 1) ?? _hole(whole);
      }
    }
    // A member of a run-time value keeps the needs of that value.
    final base = _eval(target, env, depth + 1).first;
    return _hole(whole, base.needs);
  }

  /// The enum class and constant name [e] refers to, following variables.
  (ClassInfo, String)? _enumConstant(Expression e) {
    if (e is PrefixedIdentifier) {
      final cls = project.classNamed(e.prefix.name);
      if (cls != null && cls.constants.containsKey(e.identifier.name)) {
        return (cls, e.identifier.name);
      }
    }
    return null;
  }

  List<Text> _constantMember(
    Expression whole,
    ClassInfo cls,
    String constant,
    String member,
    Env env,
    int depth,
  ) {
    if (member == 'name') return [Text.fixed(constant)];
    final declaration = cls.constants[constant]!;
    final arguments = declaration.arguments?.argumentList.arguments;
    for (final ctor in cls.constructors.values) {
      final parameters = ctor.parameters?.parameters ?? <FormalParameter>[];
      var position = 0;
      for (final parameter in parameters) {
        final named = parameter.isNamed;
        if (parameter.name?.lexeme == member && arguments != null) {
          for (final a in arguments) {
            if (named && a is NamedArgument && a.name.lexeme == member) {
              return _eval(a.argumentExpression, env, depth + 1);
            }
          }
          final positional = [
            for (final a in arguments)
              if (a is! NamedArgument) a.argumentExpression,
          ];
          if (!named && position < positional.length) {
            return _eval(positional[position], env, depth + 1);
          }
        }
        if (parameter.name?.lexeme == member) {
          final fallback = parameter.defaultClause?.value;
          if (fallback != null) return _eval(fallback, env, depth + 1);
        }
        if (!named) position++;
      }
    }
    // `Method.get.value` and similar: the constant name carries the value.
    if (_passThroughMembers.contains(member)) return [Text.fixed(constant)];
    return _hole(whole);
  }

  /// The values [function] returns, or `null` when it returns nothing usable.
  List<Text>? returns(FunctionInfo function, Env env, int depth) {
    if (depth > _maxDepth) return null;
    // An abstract member takes its value from the classes that implement it.
    final owner = function.owner;
    // With several implementations only a value they all share is certain.
    if (function.isAbstract && owner != null) {
      final found = [
        for (final sub in project.subtypesOf(owner.name))
          if (sub.methods[function.name] case final m? when !m.isAbstract)
            returns(m, env, depth + 1),
      ];
      final same = {for (final values in found) values?.first.text};
      return same.length == 1 ? found.first : null;
    }
    final values = [
      for (final e in returnedExpressions(function.body))
        if (e is! NullLiteral) ..._eval(e, env, depth + 1),
    ];
    return values.isEmpty ? null : values.take(_maxAlternatives).toList();
  }

  static const Set<String> _sameText = {
    'toString', 'trim', 'toLowerCase', 'toUpperCase', 'replaceAll', //
    'replaceFirst', 'encodeComponent', 'encodeFull', 'encodeQueryComponent',
    'substring', 'padLeft', 'padRight', 'toIso8601String',
  };

  List<Text> _call(Expression e, Env env, int depth) {
    final call = index.callAt(e);
    if (call == null) return _hole(e);
    List<Text> next(Expression x) => _eval(x, env, depth + 1);
    final target = call.target;

    if (call.constructed == 'Uri' ||
        (target is SimpleIdentifier && target.name == 'Uri')) {
      return _uri(call, e, env, depth);
    }
    if (call.name == 'fromEnvironment' &&
        (call.constructed == 'String' ||
            (target is SimpleIdentifier && target.name == 'String'))) {
      final fallback = call.named('defaultValue');
      if (fallback != null) {
        return next(fallback);
      }
      final keyExpr = call.at(0);
      final key = keyExpr == null
          ? 'env'
          : next(keyExpr).first.text.replaceAll(_envStrip, '');
      return [Text('{env:$key}', literal: '')];
    }
    if (_sameText.contains(call.name)) {
      if (call.name.startsWith('encode') && call.at(0) != null) {
        return next(call.at(0)!);
      }
      if (target != null) return next(target);
    }
    if (call.name == 'resolve' && target != null && call.at(0) != null) {
      return _join(next(target), next(call.at(0)!));
    }
    if (call.name == 'replace' && target != null) {
      final path = call.named('path');
      return path == null ? next(target) : next(path);
    }
    // package:path `join`.
    if (call.name == 'join' && call.positional.length > 1) {
      var result = next(call.positional.first);
      for (final part in call.positional.skip(1)) {
        result = _join(_join(result, [const Text.fixed('/')]), next(part));
      }
      return result;
    }
    if (call.constructed == null) {
      for (final function in index.targets(call)) {
        if (function.isAbstract) continue;
        final inner = env.bind(function.node, call);
        final values = returns(function, inner, depth + 1);
        if (values != null) return values;
      }
    }
    return _hole(e);
  }

  List<Text> _uri(Call call, Expression whole, Env env, int depth) {
    List<Text> next(Expression x) => _eval(x, env, depth + 1);
    final member = call.name;
    if ((member == 'parse' || member == 'tryParse') && call.at(0) != null) {
      return next(call.at(0)!);
    }
    if (member == 'https' || member == 'http') {
      var result = [Text.fixed('$member://')];
      final authority = call.at(0);
      if (authority != null) result = _join(result, next(authority));
      final path = call.at(1);
      if (path != null) {
        result = [
          for (final head in result)
            for (final tail in next(path))
              head +
                  Text.fixed(tail.text.startsWith('/') ? '' : '/') +
                  tail,
        ];
      }
      return _query(result, call.at(2), env, depth);
    }
    final path = call.named('path');
    var result = path == null ? _hole(whole) : next(path);
    final host = call.named('host');
    if (host != null) {
      final scheme = call.named('scheme');
      result = _join(
        _join(
          scheme == null
              ? [const Text.fixed('https')]
              : next(scheme),
          [const Text.fixed('://')],
        ),
        _join(next(host), result),
      );
    }
    return _query(result, call.named('queryParameters'), env, depth);
  }

  List<Text> _query(List<Text> base, Expression? query, Env env, int depth) {
    final mapLiteral = _unwrapMapLiteral(query);
    if (mapLiteral == null) return base;
    var result = base;
    var separator = '?';
    void add(CollectionElement element) {
      if (element is MapLiteralEntry) {
        final key = _eval(element.key, env, depth + 1).first;
        final value = _eval(element.value, env, depth + 1).first;
        result = [
          for (final head in result)
            head + Text.fixed('$separator${key.text}=') + value,
        ];
        separator = '&';
      } else if (element is IfElement) {
        add(element.thenElement);
      }
    }

    mapLiteral.elements.forEach(add);
    return result;
  }

  SetOrMapLiteral? _unwrapMapLiteral(Expression? expr) {
    if (expr is SetOrMapLiteral) return expr;
    if (expr is ConditionalExpression) {
      return _unwrapMapLiteral(expr.thenExpression) ??
          _unwrapMapLiteral(expr.elseExpression);
    }
    return null;
  }
}

final RegExp _envStrip = RegExp(r'[^A-Za-z0-9_.-]');

/// The expressions a function body returns, not counting nested closures.
List<Expression> returnedExpressions(FunctionBody? body) {
  if (body is ExpressionFunctionBody) return [body.expression];
  if (body is! BlockFunctionBody) return const [];
  final result = <Expression>[];
  void visit(AstNode node) {
    if (node is FunctionExpression) return;
    if (node is ReturnStatement && node.expression != null) {
      result.add(node.expression!);
    } else if (node is YieldStatement) {
      result.add(node.expression);
    }
    for (final child in node.childEntities) {
      if (child is AstNode) visit(child);
    }
  }

  visit(body.block);
  return result;
}

class _Assignments extends RecursiveAstVisitor<void> {
  final Map<String, List<AssignmentExpression>> found = {};

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    (found[node.leftHandSide.toSource()] ??= []).add(node);
    super.visitAssignmentExpression(node);
  }
}
