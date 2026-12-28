/// Every check of the code by its rule name.
library;

import 'assertions.dart';
import 'kotlin.dart';
import 'kotlin_style.dart';
import 'layers.dart';
import 'magic.dart';
import 'network.dart';
import 'project.dart';
import 'prose.dart';
import 'recursion.dart';
import 'repository.dart';
import 'safety.dart';
import 'secrets.dart';
import 'size.dart';
import 'tests.dart';
import 'threats.dart';
import 'yagni.dart';

const Map<String, Check> codeChecks = {
  'file-length': checkFileLength,
  'functions': checkFunctions,
  'interface-members': checkInterfaces,
  'loop-bound': checkLoops,
  'recursion': checkRecursion,
  'global-state': checkGlobals,
  'dropped-result': checkDroppedResults,
  'open-closed': checkSwitches,
  'pointers': checkBannedImports,
  'positional-boolean': checkFlags,
  'fixed-wait': checkWaits,
  'assert-density': checkAssertDensity,
  'assert-proven': checkProvenAsserts,
  'magic-number': checkMagicNumbers,
  'layers': checkLayers,
  'unused': checkUnused,
  'unused-dependency': checkDependencies,
  'test-assertions': checkAssertions,
  'scenario': checkRequirements,
  'test-shares': checkTestShares,
  'substitution': checkContracts,
  'prose-comments': checkComments,
  'prose-texts': checkTexts,
  'prose-documents': checkDocuments,
  'one-readme': checkOneReadme,
  'kotlin': checkKotlin,
  'kotlin-style': checkKotlinStyle,
  'network': checkNetwork,
  'costly-widgets': checkCostly,
  'workflows': checkWorkflows,
  'binaries': checkBinaries,
  'repository': checkRepository,
  'manifest': checkManifest,
  'secrets': checkSecrets,
  'threats': checkThreats,
};
