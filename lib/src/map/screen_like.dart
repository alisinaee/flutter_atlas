/// Telling a whole page apart from a piece of one.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../types/analysis.dart';

final RegExp _pageName = RegExp(r'(Screen|Page|View)$');

/// The declarations that make up [cls]: itself and, for a stateful widget, its
/// `State`.
Iterable<ClassInfo> withStates(Project project, ClassInfo cls) sync* {
  yield cls;
  for (final other in project.allClasses) {
    if (other.unit == cls.unit &&
        other.superclass?.args.firstOrNull?.name == cls.name &&
        project.isA(other.name, 'State')) {
      yield other;
    }
  }
}

/// Whether [cls] is named like a page or lays out a scaffold of its own.
bool isPageLike(Project project, ClassInfo cls) {
  // A project's own scaffold is the frame of a page, not a page.
  if (cls.name.endsWith('Scaffold')) return false;
  if (_pageName.hasMatch(cls.name)) return true;
  final finder = _Scaffolds();
  for (final part in withStates(project, cls)) {
    part.node.accept(finder);
  }
  return finder.found;
}

class _Scaffolds extends RecursiveAstVisitor<void> {
  bool found = false;

  void _check(String name) => found = found || name.endsWith('Scaffold');

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _check(node.realTarget?.toSource() ?? node.methodName.name);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _check(node.constructorName.type.name.lexeme);
    super.visitInstanceCreationExpression(node);
  }
}
