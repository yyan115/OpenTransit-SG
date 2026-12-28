/// Dependencies point inwards, towards the domain.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as path;

import 'project.dart';
import 'safety.dart';

/// What each folder of lib may import from the app and from outside.
const Map<String, List<String>> _allowed = {
  'lib/domain/': ['lib/domain/', 'dart:', 'package:meta/'],
  'lib/data/': ['lib/domain/', 'lib/data/', 'dart:', 'package:meta/'],
  'lib/platform/': [
    'lib/domain/',
    'lib/platform/',
    'dart:',
    'package:flutter/services.dart',
  ],
  'lib/ui/': [
    'lib/domain/',
    'lib/ui/',
    'lib/l10n/',
    'dart:',
    'package:flutter/',
    'package:material_ui/',
    'package:maplibre_gl/',
    'package:intl/',
    'package:meta/',
  ],
};

class _Layers extends Visitor {
  new(super.source, super.findings);

  @override
  void visitImportDirective(ImportDirective node) {
    final String uri = node.uri.stringValue ?? '';
    final String target = uri.contains(':')
        ? uri
        : path.normalize(path.join(path.dirname(source.name), uri));
    for (final MapEntry<String, List<String>> layer in _allowed.entries) {
      if (source.name.startsWith(layer.key) &&
          !layer.value.any(target.startsWith)) {
        report('layers', node, '${layer.key} may not import $uri');
      }
    }
    super.visitImportDirective(node);
  }
}

List<Finding> checkLayers(Project project) =>
    visit(project, ['lib'], _Layers.new);
