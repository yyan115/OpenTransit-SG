/// Surviving mutants that have a recorded reason.
library;

import 'dart:convert';

import 'mutants.dart';

/// The file that lists them.
const String recordFile = 'tool/equivalents.json';

/// The identity of a mutant that stays the same when lines move.
String identity(String file, String operator, String text) =>
    '$file|$operator|$text';

/// Reads the recorded identities and their reasons.
Map<String, String> parseRecord(String json) => {
  for (final Object? entry in jsonDecode(json) as List<Object?>)
    if (entry
        case {
          'file': final String file,
          'operator': final String operator,
          'line': final String text,
          'reason': final String reason,
        }
        when reason.isNotEmpty)
      identity(file, operator, text): reason,
};

/// Survivors without a reason.
List<Mutant> unexplained(List<Mutant> survivors, Map<String, String> record) =>
    [
      for (final Mutant m in survivors)
        if (!record.containsKey(
          identity(m.place.file, m.operator, m.place.text),
        ))
          m,
    ];
