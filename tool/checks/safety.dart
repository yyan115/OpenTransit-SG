/// The rules of the Power of Ten that apply to Dart.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'project.dart';

const Set<String> _bannedImports = {'dart:ffi', 'dart:mirrors'};

/// Applies a visitor to every Dart file under [folders].
List<Finding> visit(
  Project project,
  List<String> folders,
  AstVisitor<void> Function(Source source, List<Finding> findings) visitor,
) {
  final findings = <Finding>[];
  for (final Source source in project.dartUnder(folders)) {
    source.unit!.unit.accept(visitor(source, findings));
  }
  assert(folders.isNotEmpty, 'somewhere to look');
  assert(findings.every((f) => f.file.isNotEmpty), 'each names its file');
  return findings;
}

abstract class Visitor extends RecursiveAstVisitor<void> {
  new(this.source, this.findings);

  final Source source;
  final List<Finding> findings;

  void report(String rule, AstNode node, String message) => findings.add(
    Finding(rule, source.name, source.lineOf(node.offset), message),
  );
}

/// Loops without a bound that the code shows.
class _Loops extends Visitor {
  new(super.source, super.findings);

  @override
  void visitWhileStatement(WhileStatement node) {
    report('loop-bound', node, 'write a for loop with a bound');
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    report('loop-bound', node, 'write a for loop with a bound');
    super.visitDoStatement(node);
  }
}

List<Finding> checkLoops(Project project) =>
    visit(project, codeFolders, _Loops.new);

class _Globals extends Visitor {
  new(super.source, super.findings);

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    if (!node.variables.isFinal && !node.variables.isConst) {
      report('global-state', node, 'a top level variable can change');
    }
    super.visitTopLevelVariableDeclaration(node);
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (node.isStatic && !node.fields.isFinal && !node.fields.isConst) {
      report('global-state', node, 'a static field can change');
    }
    super.visitFieldDeclaration(node);
  }
}

List<Finding> checkGlobals(Project project) =>
    visit(project, codeFolders, _Globals.new);

/// A call whose value is thrown away without saying so.
class _Dropped extends Visitor {
  new(super.source, super.findings);

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    final Expression expression = node.expression;
    if (_isCall(expression) && _reports(expression)) {
      report('dropped-result', node, 'use the value or write final _ =');
    }
    super.visitExpressionStatement(node);
  }

  static bool _isCall(Expression expression) =>
      expression is MethodInvocation ||
      expression is FunctionExpressionInvocation ||
      expression is InstanceCreationExpression;

  static bool _reports(Expression expression) {
    final DartType? type = expression.staticType;
    if (type == null || type is VoidType || type is DynamicType) {
      return false;
    }
    if (type.isDartAsyncFuture || type.isDartAsyncFutureOr) {
      return false;
    }
    if (type.isDartCoreNull || type is NeverType) {
      return false;
    }
    final Element? called = expression is MethodInvocation
        ? expression.methodName.element
        : null;
    return !(called?.metadata.annotations.any(
          (a) => a.toSource().contains('awaitNotRequired'),
        ) ??
        false);
  }
}

List<Finding> checkDroppedResults(Project project) =>
    visit(project, codeFolders, _Dropped.new);

/// A default case hides a missing case of a closed set.
class _Switches extends Visitor {
  new(super.source, super.findings);

  static bool _closed(DartType? type) {
    final Element? element = type?.element;
    return element is EnumElement ||
        (element is ClassElement && element.isSealed);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    if (_closed(node.expression.staticType) &&
        node.cases.any((c) => c.guardedPattern.pattern is WildcardPattern)) {
      report('open-closed', node, 'name every case of the closed set');
    }
    super.visitSwitchExpression(node);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    if (_closed(node.expression.staticType) &&
        node.members.any((m) => m is SwitchDefault)) {
      report('open-closed', node, 'name every case of the closed set');
    }
    super.visitSwitchStatement(node);
  }
}

List<Finding> checkSwitches(Project project) =>
    visit(project, codeFolders, _Switches.new);

class _Imports extends Visitor {
  new(super.source, super.findings);

  @override
  void visitImportDirective(ImportDirective node) {
    final String uri = node.uri.stringValue ?? '';
    if (_bannedImports.contains(uri)) {
      report('pointers', node, '$uri gives access to raw memory');
    }
    super.visitImportDirective(node);
  }
}

List<Finding> checkBannedImports(Project project) =>
    visit(project, codeFolders, _Imports.new);

/// Sleeping for a set time in a test instead of waiting for a signal.
class _Waits extends Visitor {
  new(super.source, super.findings);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    if (name == 'sleep' && node.target == null) {
      report('fixed-wait', node, 'wait for a signal');
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.toSource().startsWith('Future<void>.delayed') ||
        node.toSource().startsWith('Future.delayed')) {
      report('fixed-wait', node, 'wait for a signal');
    }
    super.visitInstanceCreationExpression(node);
  }
}

List<Finding> checkWaits(Project project) =>
    visit(project, ['test', 'integration_test'], _Waits.new);

/// A boolean passed by position says nothing about its meaning at the call.
/// The lint rule of the SDK for this reports nothing, so it is checked here.
class _Flags extends Visitor {
  new(super.source, super.findings);

  @override
  void visitFormalParameterList(FormalParameterList node) {
    final bool local =
        node.parent is FunctionExpression &&
        node.parent!.parent is! FunctionDeclaration;
    if (!local) {
      for (final FormalParameter parameter in node.parameters) {
        final DartType? type = parameter.declaredFragment?.element.type;
        if (parameter.isPositional && (type?.isDartCoreBool ?? false)) {
          report('positional-boolean', parameter, 'name the parameter');
        }
      }
    }
    super.visitFormalParameterList(node);
  }
}

List<Finding> checkFlags(Project project) =>
    visit(project, ['lib'], _Flags.new);
