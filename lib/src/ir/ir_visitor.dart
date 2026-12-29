/// Syntax-only AST visitor that collects classes, functions, operations, refs, vars, and strings.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import 'ast_helpers.dart';
import 'ir_models.dart';
import 'string_slot.dart';

/// Walks a parsed compilation unit without semantic resolution and records IR facts.
class IrAstVisitor extends RecursiveAstVisitor<void> {
  /// Creates an [IrAstVisitor] for [file] using [lineInfo] for line numbers.
  IrAstVisitor(this.lineInfo, this.file);

  /// Line mapping for the parsed compilation unit.
  final LineInfo lineInfo;

  /// Project-relative POSIX file path.
  final String file;

  Map<String, ClassTypeAlias> _published = const {};

  @override
  void visitCompilationUnit(CompilationUnit node) {
    _published = publishedClasses(node);
    super.visitCompilationUnit(node);
  }

  /// Extracted classes and enums.
  final List<ClassIr> classes = [];

  /// Extracted static fields and top-level variables.
  final List<VarIr> vars = [];

  /// Extracted identifier and property references.
  final List<RefIr> refs = [];

  /// Extracted top-level functions and top-level variable bodies.
  final List<FunctionIr> funcs = [];

  /// Extracted string literals with their usage slots.
  final List<StringLiteralIr> strs = [];

  final List<OpIr> _looseOps = [];
  final List<String> _enclosingCallbacks = [];
  final List<String> _enclosingCalls = [];

  ClassIr? _currentClass;
  FunctionIr? _currentFunction;

  static final RegExp _callbackArgPattern = RegExp(
    r'^(on[A-Z]\w*|listener|builder|itemBuilder|pageBuilder|create|child|success)$',
  );

  int _line(AstNode node) => lineInfo.getLocation(node.offset).lineNumber;

  void _enterClass(ClassIr cls, void Function() visitBody) {
    final previous = _currentClass;
    _currentClass = cls;
    classes.add(cls);
    visitBody();
    _currentClass = previous;
  }

  void _enterFunctionBody(
    String name,
    AstNode node,
    int startLine,
    void Function() visitBody, {
    String? returnType,
    String? params,
  }) {
    final fn = FunctionIr(
      name: name,
      line: startLine,
      endLine: lineInfo.getLocation(node.end).lineNumber,
      returnType: returnType,
      params: params,
      file: file,
      ops: [],
    );
    final previous = _currentFunction;
    _currentFunction = fn;
    final cls = _currentClass;
    if (cls != null) {
      cls.methods.add(fn);
    } else {
      funcs.add(fn);
    }
    visitBody();
    _currentFunction = previous;
  }

  void _recordOp(OpIr op, AstNode node) {
    op.line = _line(node);
    if (_enclosingCallbacks.isNotEmpty) {
      op.callbackContext = _enclosingCallbacks.last;
    }
    if (_enclosingCalls.isNotEmpty) {
      op.enclosingCalls = _enclosingCalls.length > 6
          ? _enclosingCalls.sublist(_enclosingCalls.length - 6)
          : [..._enclosingCalls];
    }
    final branch = findEnclosingBranch(node);
    op.ifCondition = branch.ifCondition;
    op.switchCase = branch.switchCase;
    (_currentFunction?.ops ?? _looseOps).add(op);
  }

  ({
    bool hasStringSlot,
    String? stringValue,
    List<String>? positionalArgs,
    Map<String, String>? namedArgs,
    Map<String, String>? namedStrings,
  }) _extractArgs(ArgumentList argumentList) {
    final named = <String, String>{};
    final positional = <String>[];
    var hasStringSlot = false;
    String? stringValue;

    for (final arg in argumentList.arguments) {
      if (arg is NamedArgument) {
        named[arg.name.lexeme] = truncateNormalized(
          arg.argumentExpression.toSource(),
          140,
        );
      } else {
        positional.add(truncateNormalized(arg.toSource(), 140));
        if (!hasStringSlot || stringValue == null) {
          hasStringSlot = true;
          stringValue = extractStringLiteral(arg);
        }
      }
    }

    Map<String, String>? namedStrings;
    for (final arg in argumentList.arguments) {
      if (arg is NamedArgument) {
        final literal = extractStringLiteral(arg.argumentExpression);
        if (literal != null) {
          (namedStrings ??= {})[arg.name.lexeme] = literal;
        }
      }
    }

    return (
      hasStringSlot: hasStringSlot,
      stringValue: stringValue,
      positionalArgs: positional.isNotEmpty ? positional : null,
      namedArgs: named.isNotEmpty ? named : null,
      namedStrings: namedStrings,
    );
  }

  void _walkArguments(String owner, ArgumentList argumentList) {
    _enclosingCalls.add(owner);
    for (final arg in argumentList.arguments) {
      if (arg is NamedArgument &&
          _callbackArgPattern.hasMatch(arg.name.lexeme) &&
          arg.name.lexeme != 'child') {
        _enclosingCallbacks.add('$owner.${arg.name.lexeme}');
        arg.argumentExpression.accept(this);
        _enclosingCallbacks.removeLast();
      } else {
        arg.accept(this);
      }
    }
    _enclosingCalls.removeLast();
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final namePart = node.namePart;
    final alias = _published[namePart.typeName.lexeme];
    final cls = ClassIr(
      name: alias?.name.lexeme ?? namePart.typeName.lexeme,
      extendsType: node.extendsClause?.superclass.toSource(),
      implementsTypes:
          node.implementsClause?.interfaces
              .map((e) => e.toSource())
              .toList() ??
          [],
      withTypes: [
        ...?node.withClause?.mixinTypes.map((e) => e.toSource()),
        ...?alias?.withClause.mixinTypes.map((e) => e.toSource()),
      ],
      isAbstract: alias == null &&
          (node.abstractKeyword != null || node.sealedKeyword != null),
      annotations: node.metadata.map((e) => e.name.name).toList(),
      file: file,
      line: _line(node),
      fields: extractPrimaryConstructorFields(namePart),
      methods: [],
    );
    _enterClass(cls, () => super.visitClassDeclaration(node));
  }

  @override
  void visitClassTypeAlias(ClassTypeAlias node) {
    // A published body is already listed under the alias's name.
    if (_published[node.superclass.name.lexeme] == node) return;
    final cls = ClassIr(
      name: node.name.lexeme,
      extendsType: node.superclass.toSource(),
      implementsTypes: [
        ...?node.implementsClause?.interfaces.map((e) => e.toSource()),
      ],
      withTypes: [
        for (final mixin in node.withClause.mixinTypes) mixin.toSource(),
      ],
      isAbstract: node.abstractKeyword != null || node.sealedKeyword != null,
      annotations: node.metadata.map((e) => e.name.name).toList(),
      file: file,
      line: _line(node),
      fields: {},
      methods: [],
    );
    _enterClass(cls, () => super.visitClassTypeAlias(node));
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    final enumIr = ClassIr(
      name: node.namePart.typeName.lexeme,
      extendsType: null,
      implementsTypes: [],
      withTypes: [],
      isAbstract: false,
      annotations: [],
      file: file,
      line: _line(node),
      fields: {},
      methods: [],
      isEnum: true,
    );
    _enterClass(enumIr, () => super.visitEnumDeclaration(node));
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    for (final variable in node.fields.variables) {
      final init = variable.initializer;
      final typeOrInit =
          node.fields.type?.toSource() ??
          (init == null ? 'dynamic' : truncateNormalized(init.toSource(), 60));
      _currentClass?.fields[variable.name.lexeme] = typeOrInit;

      final literal = extractStringLiteral(init);
      if (node.isStatic && literal != null) {
        vars.add(
          VarIr(
            name: '${_currentClass?.name}.${variable.name.lexeme}',
            stringValue: literal,
            file: file,
            line: _line(variable),
          ),
        );
      }
    }
    super.visitFieldDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _enterFunctionBody(
      node.name.lexeme,
      node,
      _line(node),
      () => super.visitMethodDeclaration(node),
      returnType: node.returnType?.toSource(),
      params: truncateNormalized(node.parameters?.toSource() ?? ''),
    );
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final name = 'new${node.name == null ? '' : '.${node.name!.lexeme}'}';
    final cls = _currentClass;
    // Capture @freezed redirecting factory constructor fields:
    // `const factory User({required String id, ...}) = _User;`
    if (cls != null &&
        node.factoryKeyword != null &&
        node.redirectedConstructor != null &&
        node.name == null) {
      final extracted = extractFormalParameterFields(node.parameters);
      for (final entry in extracted.entries) {
        cls.fields.putIfAbsent(entry.key, () => entry.value);
      }
    }
    _enterFunctionBody(
      name,
      node,
      _line(node),
      () => super.visitConstructorDeclaration(node),
      params: truncateNormalized(node.parameters.toSource(), 400),
    );
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.parent is CompilationUnit) {
      _enterFunctionBody(
        node.name.lexeme,
        node,
        _line(node),
        () => super.visitFunctionDeclaration(node),
        returnType: node.returnType?.toSource(),
      );
    } else {
      super.visitFunctionDeclaration(node);
    }
  }

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    for (final variable in node.variables.variables) {
      final src = variable.initializer?.toSource() ?? '';
      vars.add(
        VarIr(
          name: variable.name.lexeme,
          stringValue: extractStringLiteral(variable.initializer),
          includeSourceAndType: true,
          source: truncateNormalized(src, 200),
          typeName: node.variables.type?.toSource(),
          file: file,
          line: _line(variable),
        ),
      );
      _enterFunctionBody(
        'var:${variable.name.lexeme}',
        node,
        _line(variable),
        () => variable.accept(this),
      );
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final args = _extractArgs(node.argumentList);
    final op = OpIr(
      name: node.methodName.name,
      target: node.realTarget == null
          ? null
          : truncateNormalized(node.realTarget!.toSource(), 110),
      line: _line(node),
      typeArguments: node.typeArguments?.toSource(),
      hasStringSlot: args.hasStringSlot,
      stringValue: args.stringValue,
      positionalArgs: args.positionalArgs,
      namedArgs: args.namedArgs,
      namedStrings: args.namedStrings,
    );
    _recordOp(op, node);
    node.target?.accept(this);
    final owner = node.target == null
        ? node.methodName.name
        : '${truncateNormalized(node.target!.toSource(), 30)}.${node.methodName.name}';
    _walkArguments(owner, node.argumentList);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final fullName = node.constructorName.toSource();
    final args = _extractArgs(node.argumentList);
    final op = OpIr(
      name: fullName.split('<').first,
      target: null,
      line: _line(node),
      typeArguments: fullName.contains('<')
          ? fullName.substring(fullName.indexOf('<'))
          : null,
      isNew: true,
      hasStringSlot: args.hasStringSlot,
      stringValue: args.stringValue,
      positionalArgs: args.positionalArgs,
      namedArgs: args.namedArgs,
      namedStrings: args.namedStrings,
    );
    _recordOp(op, node);
    _walkArguments(fullName, node.argumentList);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    final args = _extractArgs(node.argumentList);
    final op = OpIr(
      name: 'call',
      target: truncateNormalized(node.function.toSource(), 110),
      line: _line(node),
      hasStringSlot: args.hasStringSlot,
      stringValue: args.stringValue,
      positionalArgs: args.positionalArgs,
      namedArgs: args.namedArgs,
      namedStrings: args.namedStrings,
    );
    _recordOp(op, node);
    node.function.accept(this);
    _walkArguments('call', node.argumentList);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    refs.add(
      RefIr(
        reference: node.toSource(),
        line: _line(node),
        className: _currentClass?.name,
        methodName: _currentFunction?.name,
      ),
    );
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    refs.add(
      RefIr(
        reference: truncateNormalized(node.toSource(), 80),
        line: _line(node),
        className: _currentClass?.name,
        methodName: _currentFunction?.name,
      ),
    );
    super.visitPropertyAccess(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == 'kIsWeb' || node.name == 'kDebugMode') {
      refs.add(
        RefIr(
          reference: node.name,
          line: _line(node),
          className: _currentClass?.name,
          methodName: _currentFunction?.name,
        ),
      );
    }
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (node.leftOperand.toSource().endsWith('statusCode')) {
      _recordOp(
        OpIr(
          name: '#status',
          target: null,
          line: _line(node),
          hasStringSlot: true,
          stringValue: truncateNormalized(node.toSource(), 60),
        ),
        node,
      );
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    if (node.leftHandSide.toSource() == 'state' && _currentClass != null) {
      _recordOp(
        OpIr(
          name: '#set',
          target: null,
          line: _line(node),
          hasStringSlot: true,
          stringValue: truncateNormalized(node.rightHandSide.toSource(), 60),
        ),
        node,
      );
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (_currentFunction != null &&
        node.parent?.parent is VariableDeclarationStatement) {
      _recordOp(
        OpIr(
          name: '#var',
          target: null,
          line: _line(node),
          hasStringSlot: true,
          stringValue: node.name.lexeme,
          source: truncateNormalized(node.initializer?.toSource() ?? '', 160),
        ),
        node,
      );
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    final literal = extractStringLiteral(node.expression);
    if (literal != null) {
      _recordOp(
        OpIr(
          name: '#ret',
          target: null,
          line: _line(node),
          hasStringSlot: true,
          stringValue: literal,
        ),
        node,
      );
    }
    super.visitExpressionFunctionBody(node);
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    _recordStringLiteral(node);
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    _recordStringLiteral(node);
    super.visitStringInterpolation(node);
  }

  @override
  void visitAdjacentStrings(AdjacentStrings node) {
    _recordStringLiteral(node);
    super.visitAdjacentStrings(node);
  }

  void _recordStringLiteral(StringLiteral node) {
    final slot = extractStringSlot(
      node,
      line: _line(node),
      className: _currentClass?.name,
      methodName: _currentFunction?.name,
    );
    if (slot != null) {
      strs.add(slot);
    }
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    _recordOp(
      OpIr(
        name: '#throw',
        target: null,
        line: _line(node),
        hasStringSlot: true,
        stringValue: truncateNormalized(node.expression.toSource(), 60),
      ),
      node,
    );
    super.visitThrowExpression(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    _recordOp(
      OpIr(
        name: '#catch',
        target: null,
        line: _line(node),
        hasStringSlot: true,
        stringValue: node.exceptionType?.toSource() ?? 'any',
      ),
      node,
    );
    super.visitCatchClause(node);
  }

  @override
  void visitIsExpression(IsExpression node) {
    _recordOp(
      OpIr(
        name: '#is',
        target: null,
        line: _line(node),
        hasStringSlot: true,
        stringValue: node.type.toSource(),
      ),
      node,
    );
    super.visitIsExpression(node);
  }
}
