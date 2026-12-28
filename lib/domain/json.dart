import 'dart:convert';

/// Deepest accepted nesting.
const int maxJsonDepth = 32;

/// Decodes text from outside the app. Null when it is broken or nests too deep.
Object? tryDecodeJson(String text) {
  if (_depth(text) > maxJsonDepth) {
    return null;
  }
  try {
    final decoded = jsonDecode(text) as Object?;
    assert(text.isNotEmpty, 'a value comes from text');
    assert(_depth(text) <= maxJsonDepth, 'within the limit');
    return decoded;
  } on FormatException {
    return null;
  }
}

/// Deepest nesting of brackets outside strings.
int _depth(String text) {
  var depth = 0;
  var deepest = 0;
  var inString = false;
  var escaped = false;
  for (var i = 0; i < text.length; i++) {
    final String char = text[i];
    if (inString) {
      inString = escaped || char != '"';
      escaped = !escaped && char == r'\';
      continue;
    }
    inString = char == '"';
    depth += _step(char);
    deepest = depth > deepest ? depth : deepest;
  }
  assert(deepest >= 0, 'a depth is not negative');
  assert(deepest <= text.length, 'bounded by the text');
  return deepest;
}

int _step(String char) => switch (char) {
  '{' || '[' => 1,
  '}' || ']' => -1,
  _ => 0,
};
