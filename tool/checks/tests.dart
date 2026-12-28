/// What the tests have to show.
library;

import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:path/path.dart' as path;

import 'project.dart';
import 'safety.dart';

const String requirementsFile = 'requirements.json';

/// Shares of unit, integration and end to end tests, as the Software
/// Engineering at Google book proposes, with room around them.
const double minUnitShare = 0.7;
const double minIntegrationShare = 0.1;
const double maxIntegrationShare = 0.25;
const double maxEndToEndShare = 0.1;

const Set<String> _testCalls = {'test', 'testWidgets'};
final RegExp _id = RegExp(r'\[([A-Z0-9]+-\d+)\]');

/// One test with its name and whether it asserts anything.
class _Case {
  new(this.source, this.line, this.name, {required this.asserts});

  final String source;
  final int line;
  final String name;
  final bool asserts;
}

class _Cases extends Visitor {
  new(super.source, super.findings, this.cases, this.helpers);

  final List<_Case> cases;

  /// Functions of this file that assert.
  final Set<String> helpers;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String name = node.methodName.name;
    final Object? first = node.argumentList.arguments.firstOrNull;
    if (_testCalls.contains(name) && first is StringLiteral) {
      final String body = node.argumentList.toSource();
      cases.add(
        _Case(
          source.name,
          source.lineOf(node.offset),
          first.stringValue ?? first.toSource(),
          asserts:
              body.contains('expect') ||
              helpers.any((h) => body.contains('$h(')),
        ),
      );
    }
    super.visitMethodInvocation(node);
  }
}

class _Helpers extends Visitor {
  new(super.source, super.findings, this.names);

  final Set<String> names;

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.functionExpression.body.toSource().contains('expect')) {
      final bool _ = names.add(node.name.lexeme);
    }
    super.visitFunctionDeclaration(node);
  }
}

List<_Case> _cases(Project project) {
  final cases = <_Case>[];
  final ignored = <Finding>[];
  for (final Source source in project.dartUnder([
    'test',
    'integration_test',
  ])) {
    final helpers = <String>{};
    source.unit!.unit.accept(_Helpers(source, ignored, helpers));
    source.unit!.unit.accept(_Cases(source, ignored, cases, helpers));
  }
  assert(ignored.isEmpty, 'collecting reports nothing');
  assert(cases.every((c) => c.source.isNotEmpty), 'each has a file');
  return cases;
}

List<Finding> checkAssertions(Project project) => [
  for (final test in _cases(project))
    if (!test.asserts)
      Finding('test-assertions', test.source, test.line, 'expects nothing'),
];

Map<String, Object?> requirements(String root) {
  final file = File(path.join(root, requirementsFile));
  if (!file.existsSync()) {
    return const {};
  }
  final Object? json = jsonDecode(file.readAsStringSync());
  return json is Map<String, Object?> ? json : const {};
}

List<Finding> checkRequirements(Project project) {
  final Map<String, Object?> wanted = requirements(project.root);
  final tested = <String>{};
  final findings = <Finding>[];
  for (final _Case test in _cases(project)) {
    final Iterable<String> ids = _id.allMatches(test.name).map((m) => m[1]!);
    tested.addAll(ids);
    if (ids.isEmpty) {
      findings.add(
        Finding('scenario', test.source, test.line, 'names no requirement'),
      );
    }
    for (final String id in ids.where((id) => !wanted.containsKey(id))) {
      findings.add(
        Finding('scenario', test.source, test.line, '$id is not a requirement'),
      );
    }
  }
  for (final String id in wanted.keys.where((id) => !tested.contains(id))) {
    findings.add(
      Finding('scenario', requirementsFile, 1, '$id has no scenario'),
    );
  }
  assert(findings.every((f) => f.rule == 'scenario'), 'one rule');
  assert(tested.every((t) => t.isNotEmpty), 'ids');
  return findings;
}

/// Unit tests live in test/unit and test/widget, tests of several real parts
/// together in test/integration and end to end tests in integration_test.
List<Finding> checkTestShares(Project project) {
  final List<_Case> all = _cases(project);
  if (all.isEmpty) {
    return [Finding('test-shares', 'test', 1, 'there are no tests')];
  }
  double share(List<String> folders) =>
      all.where((c) => folders.any(c.source.startsWith)).length / all.length;
  final double unit = share(['test/unit/', 'test/widget/', 'test/contract/']);
  final double integration = share(['test/integration/']);
  final double endToEnd = share(['integration_test/']);
  final findings = <Finding>[];
  void say(String message) =>
      findings.add(Finding('test-shares', 'test', 1, message));
  if (unit < minUnitShare) {
    say('unit tests are $unit of the tests');
  }
  if (integration < minIntegrationShare || integration > maxIntegrationShare) {
    say('integration tests are $integration of the tests');
  }
  if (endToEnd == 0 || endToEnd > maxEndToEndShare) {
    say('end to end tests are $endToEnd of the tests');
  }
  assert(unit >= 0 && unit <= 1, 'a share');
  assert(integration + endToEnd <= 1, 'shares');
  return findings;
}

String _snake(String name) => name
    .replaceAllMapped(
      RegExp('(?<=[a-z])[A-Z]'),
      (m) => '_${m[0]!.toLowerCase()}',
    )
    .toLowerCase();

/// Every implementation of an interface runs the tests of that interface.
List<Finding> checkContracts(Project project) {
  final findings = <Finding>[];
  for (final Source source in project.dartUnder(['lib'])) {
    for (final CompilationUnitMember node in source.unit!.unit.declarations) {
      if (node is! ClassDeclaration) {
        continue;
      }
      final ClassElement? element = node.declaredFragment?.element;
      if (element == null || element.isAbstract) {
        continue;
      }
      for (final InterfaceType type in element.interfaces) {
        final InterfaceElement port = type.element;
        final String from = port.library.firstFragment.source.fullName;
        if (!from.contains('lib/domain/')) {
          continue;
        }
        final contract = 'test/contract/${_snake(port.name ?? '')}_test.dart';
        final bool run = project.sources.any(
          (s) => s.name == contract && s.text.contains(element.name ?? '?'),
        );
        if (!run) {
          findings.add(
            Finding(
              'substitution',
              source.name,
              source.lineOf(node.offset),
              '${element.name} is missing from $contract',
            ),
          );
        }
      }
    }
  }
  assert(findings.every((f) => f.rule == 'substitution'), 'one rule');
  assert(findings.every((f) => f.file.startsWith('lib/')), 'in the app');
  return findings;
}
