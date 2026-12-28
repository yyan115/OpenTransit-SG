/// Code and libraries that nothing uses.
library;

import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:path/path.dart' as path;
import 'package:yaml/yaml.dart';

import 'project.dart';
import 'safety.dart';

/// Where a use counts. A use in a test alone does not.
const List<String> _users = ['lib', 'tool', 'integration_test'];

class _Declared extends Visitor {
  new(super.source, super.findings, this.declared);

  final Map<Element, (String, int)> declared;

  void _add(Element? element, AstNode node, String name) {
    final bool overrides =
        node is MethodDeclaration &&
        node.metadata.any((a) => a.name.name == 'override');
    if (element == null || name.startsWith('_') || overrides) {
      return;
    }
    declared[element] = (source.name, source.lineOf(node.offset));
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final bool entryPoint = node.metadata.any((a) => a.name.name == 'pragma');
    if (node.name.lexeme != 'main' &&
        !entryPoint &&
        node.parent is CompilationUnit) {
      _add(node.declaredFragment?.element, node, node.name.lexeme);
    }
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!node.isOperator) {
      _add(node.declaredFragment?.element, node, node.name.lexeme);
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    _add(node.declaredFragment?.element, node, node.name.lexeme);
    super.visitVariableDeclaration(node);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final Element? element = node.declaredFragment?.element;
    _add(element, node, element?.name ?? '');
    super.visitClassDeclaration(node);
  }
}

class _Used extends Visitor {
  new(super.source, super.findings, this.used);

  final Set<Element> used;

  void _add(Element? element) {
    Element? at = element?.baseElement;
    if (at is PropertyAccessorElement) {
      final bool _ = used.add(at);
      at = at.variable;
    }
    if (at != null) {
      final bool _ = used.add(at);
    }
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext()) {
      _add(node.element ?? _written(node));
    }
    super.visitSimpleIdentifier(node);
  }

  static Element? _written(SimpleIdentifier node) {
    final AstNode? parent = node.parent;
    return parent is AssignmentExpression ? parent.writeElement : null;
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _add(node.writeElement);
    super.visitAssignmentExpression(node);
  }

  @override
  void visitNamedType(NamedType node) {
    _add(node.element);
    super.visitNamedType(node);
  }

  @override
  void visitPatternField(PatternField node) {
    _add(node.element);
    super.visitPatternField(node);
  }
}

List<Finding> checkUnused(Project project) {
  final declared = <Element, (String, int)>{};
  final used = <Element>{};
  final findings = <Finding>[];
  for (final Source source in project.dartUnder(['lib'])) {
    source.unit!.unit.accept(_Declared(source, findings, declared));
  }
  for (final Source source in project.dartUnder(_users)) {
    source.unit!.unit.accept(_Used(source, findings, used));
  }
  for (final MapEntry<Element, (String, int)> entry in declared.entries) {
    final Element element = entry.key;
    final bool isUsed =
        used.contains(element) ||
        (element is PropertyInducingElement && used.contains(element.getter));
    if (!isUsed) {
      final (String file, int line) = entry.value;
      findings.add(
        Finding('unused', file, line, '${element.name} is not used'),
      );
    }
  }
  assert(findings.every((f) => f.rule == 'unused'), 'one rule');
  assert(findings.length <= declared.length, 'each declaration once');
  return findings;
}

/// Libraries in pubspec.yaml that no code imports.
List<Finding> checkDependencies(Project project) {
  final file = File(path.join(project.root, 'pubspec.yaml'));
  final Object? yaml = loadYaml(file.readAsStringSync());
  if (yaml is! YamlMap) {
    return [Finding('unused', 'pubspec.yaml', 1, 'cannot be read')];
  }
  final String imports = [for (final s in project.dart) s.text].join('\n');
  final findings = <Finding>[];
  for (final section in ['dependencies', 'dev_dependencies']) {
    final Object? packages = yaml[section];
    for (final Object? name in packages is YamlMap ? packages.keys : const []) {
      if (!imports.contains('package:$name/') &&
          name != 'flutter_localizations') {
        findings.add(
          Finding(
            'unused-dependency',
            'pubspec.yaml',
            1,
            '$name is not imported',
          ),
        );
      }
    }
  }
  assert(findings.every((f) => f.file == 'pubspec.yaml'), 'one file');
  assert(findings.every((f) => f.message.isNotEmpty), 'each says why');
  return findings;
}
