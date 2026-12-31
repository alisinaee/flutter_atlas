/// Which screen widgets an expression builds: a widget, a `Route` or `Page`, a
/// builder closure, a handler, or a function that returns one of these.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/analysis.dart';
import '../screen_like.dart';

/// Screens found in an expression, and what is still unknown about it.
class Targets {
  Targets();

  final Set<ClassInfo> screens = {};

  /// Functions whose unbound parameters hold a screen.
  final Set<AstNode> needs = {};
}

/// Looks through builders and wrappers for the widget that is finally shown.
class ScreenFinder {
  ScreenFinder(this.analysis);

  final Analysis analysis;

  /// Generated route class name to its page, e.g. auto_route's `XRoute`.
  final Map<String, Set<ClassInfo>> routeClasses = {};

  static const int _maxDepth = 16;

  /// Functions and map lookups that choose a page by the route name. Their
  /// pages are registered name by name, never all at once.
  final Set<AstNode> keyedByName = {};

  /// A page to the widgets that do nothing but show it.
  final Map<ClassInfo, Set<ClassInfo>> wrappers = {};

  /// The screens [expression] leads to.
  Targets find(Expression expression, [Env env = const Env()]) {
    final targets = Targets();
    _visit(expression, env, 0, targets, {});
    return targets;
  }

  /// The screens a function body returns.
  Targets findReturned(FunctionBody? body, [Env env = const Env()]) {
    final targets = Targets();
    for (final e in returnedExpressions(body)) {
      _visit(e, env, 0, targets, {});
    }
    return targets;
  }

  void _visit(
    Expression e,
    Env env,
    int depth,
    Targets out,
    Set<AstNode> seen,
  ) {
    if (depth > _maxDepth || !seen.add(e)) return;
    void next(Expression? x, [Env? inner]) {
      if (x != null) _visit(x, inner ?? env, depth + 1, out, seen);
    }

    switch (e) {
      case FunctionExpression():
        returnedExpressions(e.body).forEach(next);
      case ParenthesizedExpression():
        next(e.expression);
      case PostfixExpression():
        next(e.operand);
      case AsExpression():
        next(e.expression);
      case AwaitExpression():
        next(e.expression);
      case CascadeExpression():
        next(e.target);
      case AssignmentExpression():
        next(e.rightHandSide);
      case ConditionalExpression():
        next(e.thenExpression);
        next(e.elseExpression);
      case BinaryExpression():
        if (e.operator.lexeme == '??') {
          next(e.leftOperand);
          next(e.rightOperand);
        }
      case SwitchExpression():
        for (final c in e.cases) {
          next(c.expression);
        }
      case ListLiteral():
        for (final element in e.elements) {
          _element(element, next);
        }
      // `pages[type]` shows any one of them.
      case IndexExpression():
        if (!keyedByName.contains(e)) next(e.realTarget);
      case SetOrMapLiteral():
        for (final entry in e.elements.whereType<MapLiteralEntry>()) {
          next(entry.value);
        }
      case SimpleIdentifier():
        _name(e, env, next, out);
      case PrefixedIdentifier():
        if (!_tornOff(e.prefix.name, e.identifier.name, out)) {
          _member(e.prefix, e.identifier.name, next);
        }
      case ConstructorReference():
        final name = e.constructorName;
        _tornOff(name.type.name.lexeme, name.name?.name ?? 'new', out);
      case PropertyAccess():
        _member(e.realTarget, e.propertyName.name, next);
      case MethodInvocation() ||
          InstanceCreationExpression() ||
          FunctionExpressionInvocation():
        _call(e, env, next, (content) {
          final inside = Targets();
          _visit(content, env, depth + 1, inside, seen);
          return inside;
        }, out);
      default:
        break;
    }
    seen.remove(e);
  }

  void _element(CollectionElement element, void Function(Expression?) next) {
    if (element is Expression) next(element);
    if (element is SpreadElement) next(element.expression);
    if (element is IfElement) {
      _element(element.thenElement, next);
      final other = element.elseElement;
      if (other != null) _element(other, next);
    }
    if (element is ForElement) _element(element.body, next);
  }

  void _name(
    SimpleIdentifier e,
    Env env,
    void Function(Expression?, [Env?]) next,
    Targets out,
  ) {
    final declaration = analysis.resolver.lookup(e.name, e);
    switch (declaration) {
      case LocalDeclaration():
        for (final v in declaration.values) {
          if (e.offset < v.offset || e.offset > v.end) next(v);
        }
      case ParameterDeclaration():
        final found = env.argument(declaration.parameter, declaration.function);
        if (found.bound) {
          next(found.argument ?? declaration.parameter.defaultClause?.value);
        } else if (analysis.project.functionAt(declaration.function) != null) {
          out.needs.add(declaration.function);
        }
      case FieldDeclarationRef():
        _field(declaration.variable, env, next, out);
      case FunctionRef():
        returnedExpressions(declaration.function.body).forEach(next);
      case ClassRef() || null:
        break;
    }
  }

  void _field(
    VariableInfo variable,
    Env env,
    void Function(Expression?, [Env?]) next,
    Targets out,
  ) {
    if (variable.initializer != null) {
      next(variable.initializer);
      return;
    }
    if (_isPlainValue(variable.type)) return;
    for (final ctor
        in variable.owner?.constructors.values ?? <FunctionInfo>[]) {
      for (final parameter
          in ctor.parameters?.parameters ?? <FormalParameter>[]) {
        if ((parameter is FieldFormalParameter ||
                ctor.node is PrimaryConstructorDeclaration) &&
            parameter.name?.lexeme == variable.name) {
          final found = env.argument(parameter, ctor.node);
          if (found.bound) {
            next(found.argument);
          } else {
            out.needs.add(ctor.node);
          }
          return;
        }
      }
    }
  }

  static const Set<String> _plainTypes = {
    'String', 'int', 'double', 'num', 'bool', //
    'Color', 'Duration', 'DateTime', 'IconData',
  };

  /// Whether a value of [type], or each of its elements, cannot be a page.
  bool _isPlainValue(TypeRef? type) =>
      _plainTypes.contains(type?.name) ||
      const {'List', 'Set', 'Iterable'}.contains(type?.name) &&
          _plainTypes.contains(type?.args.firstOrNull?.name);

  void _member(
    Expression target,
    String name,
    void Function(Expression?, [Env?]) next,
  ) {
    final type =
        target is SimpleIdentifier &&
            analysis.project.classNamed(target.name) != null
        ? target.name
        : analysis.resolver.typeOf(target)?.name;
    if (type == null) return;
    final field = analysis.project.field(type, name);
    if (field?.initializer != null) {
      next(field!.initializer);
      return;
    }
    final method = analysis.project.method(type, name);
    if (method != null) returnedExpressions(method.body).forEach(next);
  }

  /// Adds the page [call] puts inside [cls], when [cls] is only a frame around
  /// what it is given, such as a theme or a back-button guard.
  bool _framed(
    Call call,
    ClassInfo cls,
    Targets Function(Expression content) look,
    Targets out,
  ) {
    final content = call.named('child') ?? call.named('builder');
    if (content == null || isPageLike(analysis.project, cls)) return false;
    final inside = look(content);
    final pages = inside.screens.where((c) => isPageLike(analysis.project, c));
    if (pages.isEmpty && inside.needs.isEmpty) return false;
    out.screens.addAll(pages);
    out.needs.addAll(inside.needs);
    return true;
  }

  /// Adds the page of a constructor passed on as `DetailPage.new`.
  bool _tornOff(String className, String constructor, Targets out) {
    final cls = analysis.project.classNamed(className);
    if (cls == null || !analysis.project.isWidget(cls)) return false;
    if (constructor != 'new' && cls.constructors[constructor] == null) {
      return false;
    }
    _add(cls, out);
    return true;
  }

  /// Adds the page [cls] stands for, or the pages it only loads.
  void _add(ClassInfo cls, Targets out) {
    final page = _unwrap(cls);
    final loaded = _loaded(page);
    if (loaded == null) {
      out.screens.add(page);
    } else {
      out.screens.addAll(loaded);
    }
  }

  static const Set<String> _loaders = {'FutureBuilder', 'StreamBuilder'};

  /// The pages [cls] builds once its data is there, when it is nothing but a
  /// loader; `null` when it is a page or something else.
  Set<ClassInfo>? _loaded(ClassInfo cls) {
    final project = analysis.project;
    if (isPageLike(project, cls)) return null;
    for (final part in withStates(project, cls)) {
      final build = part.methods['build'];
      if (build == null) continue;
      final values = returnedExpressions(build.body).toList();
      if (values.length != 1) return null;
      final call = analysis.calls.callAt(values.single);
      final builder = _loaders.contains(call?.constructed)
          ? call!.named('builder')
          : null;
      if (builder is! FunctionExpression) return null;
      return {
        for (final value in returnedExpressions(builder.body))
          ...find(value).screens.where((c) => isPageLike(project, c)),
      };
    }
    return null;
  }

  /// Widgets that add behaviour around a page without drawing one.
  static final RegExp _invisible = RegExp(
    r'(Provider|Builder|Consumer|Listener|Scope|SafeArea|Theme|'
    r'AnnotatedRegion|Connector)$',
  );

  /// The page [cls] stands for: itself, or the one page its `build` returns
  /// when it draws nothing of its own.
  ClassInfo _unwrap(ClassInfo cls, [Set<ClassInfo>? seen]) {
    final visited = seen ?? <ClassInfo>{};
    if (!visited.add(cls)) return cls;
    final project = analysis.project;
    for (final part in withStates(project, cls)) {
      final build = part.methods['build'];
      if (build == null) continue;
      final pages = <ClassInfo>{};
      for (final value in returnedExpressions(build.body)) {
        final page = _shown(value);
        if (page == null) return cls;
        pages.add(page);
      }
      // A private widget is how this page is built, not another page.
      if (pages.length != 1 ||
          pages.single == cls ||
          pages.single.name.startsWith('_')) {
        return cls;
      }
      final page = _unwrap(pages.single, visited);
      (wrappers[page] ??= {}).add(cls);
      return page;
    }
    return cls;
  }

  /// The page [value] constructs, looking only through invisible wrappers.
  ClassInfo? _shown(Expression value) {
    final call = analysis.calls.callAt(value);
    final name = call?.constructed;
    if (call == null || name == null) return null;
    final project = analysis.project;
    final cls = project.classNamed(name, call.unit);
    if (cls != null && project.isWidget(cls)) {
      return isPageLike(project, cls) && !_isFilled(call) ? cls : null;
    }
    if (!_invisible.hasMatch(name)) return null;
    final inner = call.named('child') ?? call.named('builder');
    if (inner is FunctionExpression) {
      final returned = returnedExpressions(inner.body);
      return returned.length == 1 ? _shown(returned.single) : null;
    }
    return inner == null ? null : _shown(inner);
  }

  static final RegExp _contentLabel = RegExp(
    r'^(child|children|body|content|builder|slivers)$|(Child|Body|Content|Builder)$',
  );

  /// Whether [call] fills the widget with content. Such a widget is a shared
  /// frame: the page is the one that decides what goes inside.
  bool _isFilled(Call call) {
    final project = analysis.project;
    for (final argument in call.arguments.arguments) {
      if (argument is NamedArgument &&
          _contentLabel.hasMatch(argument.name.lexeme)) {
        return true;
      }
      final value = argument is NamedArgument
          ? argument.argumentExpression
          : argument;
      if (value is! Expression) continue;
      final built = analysis.calls.callAt(value)?.constructed;
      final cls = built == null ? null : project.classNamed(built);
      if (cls != null && project.isWidget(cls)) return true;
    }
    return false;
  }

  static const List<String> _wrapperArguments = [
    'child', 'builder', 'pageBuilder', 'page', 'screen', 'home', 'widget', //
  ];

  void _call(
    Expression e,
    Env env,
    void Function(Expression?, [Env?]) next,
    Targets Function(Expression content) look,
    Targets out,
  ) {
    final call = analysis.calls.callAt(e);
    if (call == null) return;
    final project = analysis.project;
    final constructed = call.constructed;
    if (constructed != null) {
      final generated = routeClasses[constructed];
      final cls = project.classNamed(constructed, call.unit);
      if (cls != null && project.isWidget(cls)) {
        if (!_framed(call, cls, look, out)) _add(cls, out);
      } else if (generated != null) {
        out.screens.addAll(generated);
      } else {
        _wrapper(call, next);
      }
      return;
    }
    final targets = analysis.calls.targets(call);
    for (final function in targets) {
      if (function.isAbstract || keyedByName.contains(function.node)) continue;
      final inner = env.bind(function.node, call);
      for (final value in returnedExpressions(function.body)) {
        next(value, inner);
      }
    }
    if (targets.isNotEmpty) return;
    // A builder the widget was given: `routeBuilder(context)`.
    final invoked = e is MethodInvocation && e.target == null ? e : null;
    if (invoked != null) {
      final declaration = analysis.resolver.lookup(
        invoked.methodName.name,
        invoked,
      );
      if (declaration is FieldDeclarationRef ||
          declaration is ParameterDeclaration) {
        _name(invoked.methodName, env, next, out);
        return;
      }
    }
    _wrapper(call, next);
  }

  /// Looks into the arguments of a package object that shows another widget:
  /// providers, transition pages, routes, handlers.
  void _wrapper(Call call, void Function(Expression?, [Env?]) next) {
    final name = call.constructed ?? call.name;
    final project = analysis.project;
    final isRoute =
        project.isA(name, 'Route') ||
        project.isA(name, 'Page') ||
        name.endsWith('Route') ||
        name.endsWith('Page') ||
        name == 'Handler' ||
        name.endsWith('Transition');
    for (final a in call.arguments.arguments) {
      if (a is NamedArgument) {
        final label = a.name.lexeme;
        if (isRoute ||
            _wrapperArguments.contains(label) ||
            label.endsWith('Builder') && label != 'itemBuilder' ||
            label == 'handlerFunc') {
          if (label != 'transitionsBuilder' &&
              label != 'errorBuilder' &&
              label != 'loadingBuilder') {
            next(a.argumentExpression);
          }
        }
      } else if (isRoute) {
        next(a.argumentExpression);
      }
    }
  }
}
