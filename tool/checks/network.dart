/// The app talks to LTA and to nothing else.
library;

import 'package:analyzer/dart/ast/ast.dart';

import 'project.dart';
import 'safety.dart';

/// Hosts that may appear in the text of the code.
const Set<String> _hosts = {
  'data.gov.sg',
  'datamall2.mytransport.sg',
  'www.openstreetmap.org',
};

/// The only files that may open a connection.
const Set<String> _senders = {
  'lib/data/http_get.dart',
  'lib/data/lta_client.dart',
};

const Set<String> _connecting = {
  'HttpClient',
  'RawSocket',
  'Socket',
  'WebSocket',
};

class _Network extends Visitor {
  new(super.source, super.findings);

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    final Uri? uri = node.value.contains('://')
        ? Uri.tryParse(node.value)
        : null;
    if (uri != null && uri.scheme.startsWith('http')) {
      if (!_hosts.contains(uri.host)) {
        report('network', node, '${uri.host} is not an allowed host');
      }
    }
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_connecting.contains(node.name) && !_senders.contains(source.name)) {
      report('network', node, 'only the LTA client opens a connection');
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitNamedType(NamedType node) {
    if (_connecting.contains(node.name.lexeme) &&
        !_senders.contains(source.name)) {
      report('network', node, 'only the LTA client opens a connection');
    }
    super.visitNamedType(node);
  }
}

List<Finding> checkNetwork(Project project) =>
    visit(project, ['lib'], _Network.new);

/// Widgets and calls that are costly to draw.
const Set<String> _costly = {
  'ClipPath',
  'IntrinsicHeight',
  'IntrinsicWidth',
  'Opacity',
  'saveLayer',
};

class _Costly extends Visitor {
  new(super.source, super.findings);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_costly.contains(node.name)) {
      report('costly-widgets', node, '${node.name} is costly to draw');
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitNamedType(NamedType node) {
    if (_costly.contains(node.name.lexeme)) {
      report('costly-widgets', node, '${node.name.lexeme} is costly to draw');
    }
    super.visitNamedType(node);
  }
}

List<Finding> checkCostly(Project project) =>
    visit(project, ['lib'], _Costly.new);
