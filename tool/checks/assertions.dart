/// Two assertions for each function on average, the fifth rule of the Power of
/// Ten. A function here is one with a block body, because only statements can
/// hold an assertion. Asserts of constructor initialisers count.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';

import 'functions.dart';
import 'project.dart';
import 'safety.dart';

const double minAssertDensity = 2;
const String _generatedMethod = 'debugFillProperties';

/// An assertion about constants alone can be proven and checks nothing.
class _Proven extends Visitor {
  new(super.source, super.findings);

  void _check(Expression condition, AstNode node) {
    final names = _Names();
    condition.accept(names);
    if (!names.changing) {
      report('assert-proven', node, 'this can never fail or never hold');
    }
  }

  @override
  void visitAssertStatement(AssertStatement node) {
    _check(node.condition, node);
    super.visitAssertStatement(node);
  }

  @override
  void visitAssertInitializer(AssertInitializer node) {
    _check(node.condition, node);
    super.visitAssertInitializer(node);
  }
}

/// Whether an expression reads anything that can differ between runs.
class _Names extends RecursiveAstVisitor<void> {
  bool changing = false;

  @override
  void visitThisExpression(ThisExpression node) => changing = true;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final Element? element = node.element;
    final bool fixed =
        element == null ||
        element is InterfaceElement ||
        (element is PropertyAccessorElement && element.variable.isConst) ||
        (element is VariableElement && element.isConst);
    changing = changing || !fixed;
  }
}

List<Finding> checkProvenAsserts(Project project) =>
    visit(project, ['lib', 'tool'], _Proven.new);

List<Finding> checkAssertDensity(Project project) {
  var functions = 0;
  var asserts = 0;
  for (final Source source in project.dartUnder(['lib'])) {
    for (final FunctionInfo function in functionsIn(source)) {
      asserts += function.asserts;
      if (function.name != 'closure' &&
          function.name != _generatedMethod &&
          function.body is BlockFunctionBody) {
        functions++;
      }
    }
  }
  final double density = functions == 0
      ? minAssertDensity
      : asserts / functions;
  assert(density >= 0, 'a density');
  assert(functions >= 0 && asserts >= 0, 'counts');
  return [
    if (density < minAssertDensity)
      Finding(
        'assert-density',
        'lib',
        1,
        '${density.toStringAsFixed(1)} assertions for each function',
      ),
  ];
}
