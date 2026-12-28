/// Numbers that stand in the code without a name.
library;

import 'package:analyzer/dart/ast/ast.dart';

import 'project.dart';
import 'safety.dart';

const Set<num> _plain = {0, 1};

class _Numbers extends Visitor {
  new(super.source, super.findings);

  void _check(Expression node, num? value) {
    if (value == null || _plain.contains(value) || _named(node)) {
      return;
    }
    report('magic-number', node, 'give $value a name');
  }

  /// A number inside a constant declaration or an annotation has a name.
  static bool _named(AstNode node) {
    for (AstNode? at = node.parent; at != null; at = at.parent) {
      if (at is VariableDeclarationList && at.isConst) {
        return true;
      }
      if (at is Annotation || at is EnumConstantDeclaration) {
        return true;
      }
      if (at is FunctionBody) {
        return false;
      }
    }
    return false;
  }

  @override
  void visitIntegerLiteral(IntegerLiteral node) => _check(node, node.value);

  @override
  void visitDoubleLiteral(DoubleLiteral node) => _check(node, node.value);
}

List<Finding> checkMagicNumbers(Project project) =>
    visit(project, codeFolders, _Numbers.new);
