/// The small changes that the tests have to notice.
library;

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// One change of one place in one file.
class Mutant {
  /// Replaces the text between [start] and [end] with [replacement].
  const new(
    this.place,
    this.operator,
    this.replacement, {
    required this.start,
    required this.end,
  });

  /// Where the change is.
  final Place place;

  /// The kind of change.
  final String operator;

  /// The new text.
  final String replacement;

  /// Offset of the first replaced character.
  final int start;

  /// Offset after the last replaced character.
  final int end;

  /// The file with this change.
  String apply(String text) => text.replaceRange(start, end, replacement);

  @override
  String toString() => '${place.file}:${place.line} $operator: ${place.text}';
}

/// A line of a file, and the lines of the function around it.
class Place {
  /// A line of [file] with its trimmed [text].
  const new(this.file, this.line, this.text, {required this.lines});

  /// Path from the project root.
  final String file;

  /// Line number from 1.
  final int line;

  /// The line without its indentation.
  final String text;

  /// First and last line of the function around the change.
  final (int, int) lines;
}

const Map<String, String> _swaps = {
  '==': '!=',
  '!=': '==',
  '<': '<=',
  '<=': '<',
  '>': '>=',
  '>=': '>',
  '&&': '||',
  '||': '&&',
  '+': '-',
  '-': '+',
  '*': '/',
  '/': '*',
};

const Set<String> _logic = {'&&', '||'};
const String _generated = 'debugFillProperties';

/// Every mutant of one Dart file.
List<Mutant> mutantsOf(String file, String text) {
  final CompilationUnit unit = parseString(content: text).unit;
  final found = <Mutant>[];
  unit.accept(_Finder(file, text, unit, found));
  assert(found.every((m) => m.start <= m.end), 'ranges');
  assert(found.every((m) => m.end <= text.length), 'inside the file');
  return found;
}

class _Finder extends RecursiveAstVisitor<void> {
  new(this.file, this.text, this.unit, this.found);

  final String file;
  final String text;
  final CompilationUnit unit;
  final List<Mutant> found;

  void _add(AstNode node, String operator, String replacement) {
    final int line = unit.lineInfo.getLocation(node.offset).lineNumber;
    found.add(
      Mutant(
        Place(
          file,
          line,
          text.split('\n')[line - 1].trim(),
          lines: _around(node),
        ),
        operator,
        replacement,
        start: node.offset,
        end: node.end,
      ),
    );
  }

  (int, int) _around(AstNode node) {
    var at = node;
    for (; at.parent != null; at = at.parent!) {
      if (at is FunctionDeclaration || at is ClassMember) {
        break;
      }
    }
    return (
      unit.lineInfo.getLocation(at.offset).lineNumber,
      unit.lineInfo.getLocation(at.end).lineNumber,
    );
  }

  /// Makes a condition always hold and never hold.
  void _force(Expression condition) {
    if (condition is BooleanLiteral) {
      return;
    }
    _add(condition, 'always', 'true');
    _add(condition, 'never', 'false');
  }

  @override
  void visitAssertStatement(AssertStatement node) {}

  @override
  void visitAssertInitializer(AssertInitializer node) {}

  @override
  void visitAnnotation(Annotation node) {}

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.name.lexeme != _generated) {
      super.visitMethodDeclaration(node);
    }
  }

  @override
  void visitIfStatement(IfStatement node) {
    if (node.caseClause == null) {
      _force(node.expression);
    }
    super.visitIfStatement(node);
  }

  @override
  void visitIfElement(IfElement node) {
    if (node.caseClause == null) {
      _force(node.expression);
    }
    super.visitIfElement(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    _force(node.condition);
    super.visitConditionalExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final String operator = node.operator.lexeme;
    final String? other = _swaps[operator];
    if (other != null) {
      _add(
        node,
        'swap $operator',
        '${node.leftOperand.toSource()} $other '
            '${node.rightOperand.toSource()}',
      );
    }
    if (_logic.contains(operator)) {
      _force(node.leftOperand);
      _force(node.rightOperand);
    }
    if (operator == '??') {
      _add(node, 'fallback only', node.rightOperand.toSource());
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    if (node.operator.lexeme == '!') {
      _add(node, 'drop not', node.operand.toSource());
    }
    super.visitPrefixExpression(node);
  }

  @override
  void visitBooleanLiteral(BooleanLiteral node) =>
      _add(node, 'flip', '${!node.value}');

  @override
  void visitIntegerLiteral(IntegerLiteral node) {
    if (!_looks(node)) {
      _add(node, 'one more', '${(node.value ?? 0) + 1}');
    }
  }

  /// Whether the number is a size or a colour on screen. Changing one changes
  /// how the app looks and nothing that it does.
  bool _looks(AstNode node) {
    if (!file.startsWith('lib/ui/')) {
      return false;
    }
    for (AstNode? at = node.parent; at != null; at = at.parent) {
      if (at is VariableDeclarationList) {
        final String type = at.type?.toSource() ?? '';
        return at.isConst && (type == 'double' || type == 'Color');
      }
    }
    return false;
  }

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    final Expression inner = node.expression;
    final Expression call = inner is AwaitExpression ? inner.expression : inner;
    // The methods of State that a widget extends do nothing.
    final bool empty =
        call is MethodInvocation && call.target is SuperExpression;
    if (!empty &&
        (call is MethodInvocation || call is FunctionExpressionInvocation)) {
      _add(node, 'skip call', ';');
    }
    super.visitExpressionStatement(node);
  }
}
