/// Limits of size and tangle.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';

import 'functions.dart';
import 'project.dart';

const int maxFunctionLines = 60;
const int maxFileLines = 400;
const int maxComplexity = 10;
const int maxNesting = 4;
const int maxParameters = 5;
const int maxInterfaceMembers = 5;

List<Finding> checkFileLength(Project project) => [
  for (final source in project.sources)
    if (source.lines.length > maxFileLines && !source.name.endsWith('.arb'))
      Finding(
        'file-length',
        source.name,
        source.lines.length,
        'a file has $maxFileLines lines at most',
      ),
];

List<Finding> checkFunctions(Project project) => [
  for (final source in project.dart)
    for (final FunctionInfo function in functionsIn(source))
      ..._function(source, function),
];

Iterable<Finding> _function(Source source, FunctionInfo function) sync* {
  Finding found(String rule, String message) =>
      Finding(rule, source.name, function.line, '${function.name} $message');
  if (function.lines > maxFunctionLines) {
    yield found('function-length', 'has ${function.lines} lines');
  }
  if (function.complexity > maxComplexity) {
    yield found('complexity', 'has complexity ${function.complexity}');
  }
  if (function.nesting > maxNesting) {
    yield found('nesting', 'nests ${function.nesting} deep');
  }
  if (function.parameters > maxParameters) {
    yield found('parameters', 'takes ${function.parameters} parameters');
  }
}

List<Finding> checkInterfaces(Project project) {
  final findings = <Finding>[];
  for (final Source source in project.dart) {
    source.unit!.unit.accept(_Interfaces(source, findings));
  }
  return findings;
}

class _PublicMethods extends RecursiveAstVisitor<void> {
  int total = 0;

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!node.name.lexeme.startsWith('_')) {
      total++;
    }
  }
}

class _Interfaces extends RecursiveAstVisitor<void> {
  new(this.source, this.findings);

  final Source source;
  final List<Finding> findings;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final ClassElement? element = node.declaredFragment?.element;
    final count = _PublicMethods();
    node.visitChildren(count);
    final int members = count.total;
    if (element != null && element.isInterface && element.isAbstract) {
      if (members > maxInterfaceMembers) {
        findings.add(
          Finding(
            'interface-members',
            source.name,
            source.lineOf(node.offset),
            '${element.name} has $members members',
          ),
        );
      }
    }
    super.visitClassDeclaration(node);
  }
}
