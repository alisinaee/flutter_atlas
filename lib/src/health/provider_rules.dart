import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'provider_types.dart';

/// Reports `Provider` / `BlocProvider` lookups for a project-defined type that
/// no provider in the app supplies.
class ProviderMissingRule extends Rule {
  const ProviderMissingRule();

  @override
  String get id => 'provider-missing';

  @override
  String get summary =>
      'A widget looks up a Bloc or Provider type from BuildContext that is never provided in the app.';

  @override
  Iterable<Finding> run(RuleContext context) {
    final scan = _ProviderScan();
    for (final file in context.ir) {
      final path = asString(file['f']) ?? '';
      final parsed = context.parseFile(path);
      // A file that cannot be read may hold the missing provider.
      if (parsed == null) return const [];
      parsed.unit.accept(
        _ProviderVisitor(
          scan,
          path,
          context.readFile(path)!,
          (node) => parsed.lineInfo.getLocation(node.offset).lineNumber,
        ),
      );
    }
    // A provider of unknown type could supply any of the looked-up types.
    if (scan.hasUnreadableProvider) return const [];

    return [
      for (final entry in scan.lookups.entries)
        if (scan.declaredClasses.contains(entry.key) &&
            !scan.provided.any((p) => context.isSubtypeOf(p, entry.key)))
          _finding(entry.key, entry.value),
    ];
  }

  Finding _finding(String type, List<Evidence> lookups) => Finding(
    rule: id,
    severity: Severity.risk,
    title: '$type is read from BuildContext but never provided',
    detail:
        'Widgets look up $type via Provider or BlocProvider, '
        'but no matching provider for $type was found anywhere in the app.',
    evidence: dedupeEvidence(lookups),
    fix: 'Wrap the widget subtree with a provider that supplies $type.',
  );
}

class _ProviderScan {
  final Set<String> declaredClasses = {};
  final Set<String> provided = {};
  final Map<String, List<Evidence>> lookups = {};
  bool hasUnreadableProvider = false;
}

const Set<String> _providerClasses = {
  'BlocProvider',
  'RepositoryProvider',
  'Provider',
  'InheritedProvider',
  'ChangeNotifierProvider',
  'ValueListenableProvider',
  'ListenableProvider',
  'FutureProvider',
  'StreamProvider',
};

/// Providers whose value type differs from the type of the object passed in.
const Set<String> _wrappingProviders = {
  'FutureProvider',
  'StreamProvider',
  'ValueListenableProvider',
};

const Set<String> _blocConsumers = {
  'BlocBuilder',
  'BlocListener',
  'BlocConsumer',
  'BlocSelector',
};

bool _isProviderClass(String name) =>
    _providerClasses.contains(name) ||
    RegExp(r'^(\w*)ProxyProvider\d?$').hasMatch(name);

/// The class, type arguments and arguments of a call or constructor.
class _Call {
  _Call(this.className, this.typeArgs, this.arguments);

  final String className;
  final List<String> typeArgs;
  final ArgumentList arguments;

  Expression? named(String name) {
    for (final argument in arguments.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == name) {
        return argument.argumentExpression;
      }
    }
    return null;
  }

  /// Reads `const prefix.Name<A>.named(` however the parser shaped it.
  static _Call? of(AstNode node, ArgumentList arguments, String source) {
    var callee = source.substring(node.offset, arguments.offset).trim();
    callee = callee.replaceFirst(RegExp(r'^(const|new)\s+'), '');
    final open = callee.indexOf('<');
    final close = callee.lastIndexOf('>');
    final hasTypes = open >= 0 && close > open;
    final head = hasTypes ? callee.substring(0, open) : callee;
    final names = head.split('.').map((s) => s.trim());
    final className = names.firstWhere(
      (s) => s.startsWith(RegExp('[A-Z]')),
      orElse: () => '',
    );
    if (className.isEmpty) return null;
    final types = hasTypes
        ? splitGenericArgs(callee.substring(0, close + 1))
        : const <String>[];
    return _Call(className, types, arguments);
  }
}

class _ProviderVisitor extends RecursiveAstVisitor<void> {
  _ProviderVisitor(this.scan, this.path, this.source, this.lineOf);

  final _ProviderScan scan;
  final String path;
  final String source;
  final int Function(AstNode) lineOf;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    scan.declaredClasses.add(node.namePart.typeName.lexeme);
    // A project subclass of a provider hides what it supplies.
    final base = baseTypeName(node.extendsClause?.superclass.toSource());
    if (base != null && _isProviderClass(base)) {
      scan.hasUnreadableProvider = true;
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _inspect(node, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!_recordLookup(node)) _inspect(node, node.argumentList);
    super.visitMethodInvocation(node);
  }

  void _inspect(Expression node, ArgumentList arguments) {
    final call = _Call.of(node, arguments, source);
    if (call == null) return;
    if (_isProviderClass(call.className)) {
      final type = providedType(
        node,
        typeArgs: call.typeArgs,
        isProxy: call.className.contains('ProxyProvider'),
        isWrapping: _wrappingProviders.contains(call.className),
        value: call.named('value') ?? call.named('create'),
      );
      if (type == null) {
        scan.hasUnreadableProvider = true;
      } else {
        scan.provided.add(type);
      }
    } else if (call.className.startsWith('Multi') &&
        call.className.endsWith('Provider')) {
      if (!_isReadableList(call.named('providers'))) {
        scan.hasUnreadableProvider = true;
      }
    } else if (_blocConsumers.contains(call.className) &&
        call.named('bloc') == null &&
        call.typeArgs.isNotEmpty) {
      _addLookup(call.typeArgs.first, node);
    }
  }

  /// True when every entry of a `providers:` list is written out in place.
  bool _isReadableList(Expression? list) {
    if (list is! ListLiteral) return false;
    bool readable(CollectionElement element) {
      if (element is IfElement) {
        final other = element.elseElement;
        return readable(element.thenElement) &&
            (other == null || readable(other));
      }
      if (element is ForElement) return readable(element.body);
      final ArgumentList arguments;
      if (element is InstanceCreationExpression) {
        arguments = element.argumentList;
      } else if (element is MethodInvocation) {
        arguments = element.argumentList;
      } else {
        return false;
      }
      final call = _Call.of(element, arguments, source);
      return call != null && _isProviderClass(call.className);
    }

    return list.elements.every(readable);
  }

  bool _recordLookup(MethodInvocation node) {
    final types = node.typeArguments?.arguments;
    if (types == null || types.isEmpty) return false;
    final name = node.methodName.name;
    final target = node.realTarget?.toSource() ?? '';
    final onContext =
        const {'read', 'watch', 'select'}.contains(name) &&
        target.toLowerCase().endsWith('context');
    final viaOf =
        name == 'of' &&
        const {
          'Provider',
          'BlocProvider',
          'RepositoryProvider',
        }.contains(target);
    if (!onContext && !viaOf) return false;
    _addLookup(types.first.toSource(), node);
    return true;
  }

  void _addLookup(String type, AstNode node) {
    // `T?` lookups may legitimately find nothing; guarded ones are handled.
    if (type.endsWith('?') || _isCaught(node)) return;
    final base = baseTypeName(type);
    if (base == null) return;
    (scan.lookups[base] ??= []).add(Evidence(path, lineOf(node)));
  }

  bool _isCaught(AstNode node) {
    for (AstNode? n = node; n != null; n = n.parent) {
      final parent = n.parent;
      if (parent is TryStatement &&
          parent.body == n &&
          parent.catchClauses.isNotEmpty) {
        return true;
      }
    }
    return false;
  }
}
