import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/data/bundled_network.dart';
import 'package:opentransit_sg/data/lta_parser.dart';
import 'package:opentransit_sg/data/polyline.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/backup.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/json.dart';

import '../../support/lta_samples.dart';
import '../../support/sample.dart';

const int _rounds = 3000;
const int _seed = 83139;
const int _longest = 80;
const int _edits = 4;
const int _lead = 5;
const int _alight = 2;
const String _marks = '{}[]",:.-0123456789 truefalsnNaeAB_\\\u{1f68c}';
final List<int> _letters = _marks.runes.toList();

String _noise(Random random) => String.fromCharCodes([
  for (var i = random.nextInt(_longest); i > 0; i--)
    _letters[random.nextInt(_letters.length)],
]);

/// A real document with a few characters changed, added or removed.
String _damaged(String text, Random random) {
  var result = text;
  for (int i = random.nextInt(_edits) + 1; i > 0; i--) {
    final int at = random.nextInt(result.length);
    final int end = min(result.length, at + random.nextInt(_edits));
    result = result.replaceRange(at, end, _noise(random));
  }
  return result;
}

/// Runs every reader on the text. A reader may refuse, but never crashes.
void _read(String text) {
  final Object? backup = decodeBackup(text);
  final Object? request = AlertRequest.decode(text);
  expect(backup == null || request == null, isTrue);
  final Object? json = tryDecodeJson(text);
  if (json is Map<String, Object?>) {
    expect(parseBoard(json, stopA, monday).stopCode, stopA);
    expect(parseStops([json]).length, lessThanOrEqualTo(1));
    expect(parsePatterns([json]).length, lessThanOrEqualTo(1));
    expect(parseTrainNotices(json).length, lessThanOrEqualTo(1));
    expect(parseFloodNotices(json, monday), isA<List<Object>>());
  }
  try {
    expect(parseBundle(text).network.patterns, isNotEmpty);
  } on MalformedData {
    expect(text, isA<String>());
  }
}

void main() {
  test('[DATA-4] noise is refused or read, never a crash', () {
    final random = Random(_seed);
    for (var round = 0; round < _rounds; round++) {
      _read(_noise(random));
    }
  });

  test('[DATA-4] damaged documents are refused or read', () {
    final random = Random(_seed);
    final List<String> documents = [
      busArrivalSample,
      bundle,
      trainDisrupted,
      floods,
      jsonEncode({
        'version': 1,
        'settings': {'theme': 'dark', 'leadMinutes': _lead},
        'favourites': [
          {'stop': stopA, 'group': 'morning'},
        ],
      }),
      jsonEncode({
        'type': 'ride',
        'service': '1',
        'stops': [0, _alight],
      }),
    ];
    for (var round = 0; round < _rounds; round++) {
      _read(_damaged(documents[round % documents.length], random));
    }
  });

  test('[DATA-4] any text is a line of points or nothing', () {
    final random = Random(_seed);
    for (var round = 0; round < _rounds; round++) {
      final String text = _noise(random);
      expect(decodePolyline(text).length, lessThanOrEqualTo(text.length));
    }
  });
}
