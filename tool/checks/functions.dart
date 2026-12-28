/// Measures every function of a file. A closure counts as a function of its
/// own, so its lines and branches are not counted for the one around it.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'project.dart';

class FunctionInfo {
  new(this.name, this.node, this.body, this.parameters);

  final String name;
  final AstNode node;
  final FunctionBody body;
  final int parameters;
  int line = 0;
  int lines = 0;
  int complexity = 1;
  int nesting = 0;
  int asserts = 0;
}

/// Parameters passed up to a super class are not counted.
int parameterCount(FormalParameterList? list) => list == null
    ? 0
    : list.parameters.where((p) => !p.toSource().contains('super.')).length;

List<FunctionInfo> functionsIn(Source source) {
  final collector = _Collector();
  source.unit!.unit.accept(collector);
  for (final FunctionInfo function in collector.functions) {
    _measure(source, function);
  }
  return collector.functions;
}

void _measure(Source source, FunctionInfo function) {
  final int start = source.lineOf(function.node.offset);
  final int end = source.lineOf(function.node.end);
  final visitor = _Body(source);
  function.body.accept(visitor);
  final AstNode node = function.node;
  if (node is ConstructorDeclaration) {
    function.asserts += node.initializers.whereType<AssertInitializer>().length;
  }
  assert(end >= start, 'ends after it starts');
  function
    ..line = start
    ..lines = end - start + 1 - visitor.closureLines
    ..complexity += visitor.branches
    ..nesting = visitor.deepest
    ..asserts += visitor.asserts;
  assert(function.lines > 0, 'at least one line');
}

class _Collector extends RecursiveAstVisitor<void> {
  final List<FunctionInfo> functions = [];

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    functions.add(
      FunctionInfo(
        node.name.lexeme,
        node,
        node.functionExpression.body,
        parameterCount(node.functionExpression.parameters),
      ),
    );
    node.functionExpression.body.accept(this);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.body is! EmptyFunctionBody) {
      functions.add(
        FunctionInfo(
          node.name.lexeme,
          node,
          node.body,
          parameterCount(node.parameters),
        ),
      );
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    functions.add(
      FunctionInfo(
        'constructor',
        node,
        node.body,
        parameterCount(node.parameters),
      ),
    );
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    if (node.parent is! FunctionDeclaration) {
      functions.add(
        FunctionInfo(
          'closure',
          node,
          node.body,
          parameterCount(node.parameters),
        ),
      );
    }
    super.visitFunctionExpression(node);
  }
}

class _Body extends RecursiveAstVisitor<void> {
  new(this.source);

  final Source source;
  int branches = 0;
  int asserts = 0;
  int deepest = 0;
  int closureLines = 0;
  int _depth = 0;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    final int first = source.lineOf(node.body.offset);
    final int last = source.lineOf(node.body.end);
    closureLines += last - first;
  }

  void _nested(void Function() visit) {
    branches++;
    _depth++;
    deepest = _depth > deepest ? _depth : deepest;
    visit();
    _depth--;
  }

  @override
  void visitIfStatement(IfStatement node) {
    final AstNode? parent = node.parent;
    if (parent is IfStatement && parent.elseStatement == node) {
      branches++;
      super.visitIfStatement(node);
      return;
    }
    _nested(() => super.visitIfStatement(node));
  }

  @override
  void visitForStatement(ForStatement node) =>
      _nested(() => super.visitForStatement(node));

  @override
  void visitWhileStatement(WhileStatement node) =>
      _nested(() => super.visitWhileStatement(node));

  @override
  void visitSwitchStatement(SwitchStatement node) =>
      _nested(() => super.visitSwitchStatement(node));

  @override
  void visitTryStatement(TryStatement node) {
    branches += node.catchClauses.length - 1;
    _nested(() => super.visitTryStatement(node));
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    branches++;
    super.visitConditionalExpression(node);
  }

  @override
  void visitIfElement(IfElement node) {
    branches++;
    super.visitIfElement(node);
  }

  @override
  void visitForElement(ForElement node) {
    branches++;
    super.visitForElement(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final TokenType type = node.operator.type;
    final bool choice =
        type == TokenType.AMPERSAND_AMPERSAND ||
        type == TokenType.BAR_BAR ||
        type == TokenType.QUESTION_QUESTION;
    if (choice && node.thisOrAncestorOfType<Assertion>() == null) {
      branches++;
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitAssertStatement(AssertStatement node) {
    asserts++;
    super.visitAssertStatement(node);
  }
}
