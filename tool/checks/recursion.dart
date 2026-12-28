/// The call graph of the project, which may not have a cycle.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

import 'project.dart';
import 'safety.dart';

class _Calls extends Visitor {
  new(super.source, super.findings, this.graph, this.places);

  final Map<Element, Set<Element>> graph;
  final Map<Element, (String, int)> places;
  Element? _current;

  void _inside(Element? element, AstNode node, void Function() visit) {
    final Element? outer = _current;
    if (element != null) {
      _current = element;
      places[element] = (source.name, source.lineOf(node.offset));
    }
    visit();
    _current = outer;
  }

  void _call(Element? target) {
    final Element? from = _current;
    final Element? to = target?.baseElement;
    if (from != null && to is ExecutableElement) {
      final bool _ = graph.putIfAbsent(from, () => {}).add(to);
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) => _inside(
    node.declaredFragment?.element,
    node,
    () => super.visitFunctionDeclaration(node),
  );

  @override
  void visitMethodDeclaration(MethodDeclaration node) => _inside(
    node.declaredFragment?.element,
    node,
    () => super.visitMethodDeclaration(node),
  );

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null ||
        node.target is ThisExpression ||
        node.methodName.element?.enclosingElement is ExtensionElement) {
      _call(node.methodName.element);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final Element? element = node.element;
    if (element is GetterElement && node.parent is! PropertyAccess) {
      _call(element);
    }
    super.visitSimpleIdentifier(node);
  }
}

/// Functions that call themselves, directly or through others.
List<Finding> checkRecursion(Project project) {
  final graph = <Element, Set<Element>>{};
  final places = <Element, (String, int)>{};
  final findings = <Finding>[];
  for (final Source source in project.dartUnder(codeFolders)) {
    source.unit!.unit.accept(_Calls(source, findings, graph, places));
  }
  for (final Element start in graph.keys) {
    if (_reaches(graph, start, start)) {
      final (String file, int line) = places[start] ?? ('?', 0);
      findings.add(
        Finding('recursion', file, line, '${start.name} calls itself'),
      );
    }
  }
  assert(findings.every((f) => f.rule == 'recursion'), 'one rule');
  assert(findings.length <= graph.length, 'one finding for each function');
  return findings;
}

bool _reaches(Map<Element, Set<Element>> graph, Element from, Element to) {
  final seen = <Element>{};
  final pending = <Element>[...graph[from] ?? const {}];
  for (var step = 0; step < graph.length * graph.length; step++) {
    if (pending.isEmpty) {
      return false;
    }
    final Element next = pending.removeLast();
    if (next == to) {
      return true;
    }
    if (seen.add(next)) {
      pending.addAll(graph[next] ?? const {});
    }
  }
  assert(pending.isEmpty, 'every call was followed');
  return false;
}
