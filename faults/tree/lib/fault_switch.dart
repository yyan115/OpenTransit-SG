enum Colour { red, green }

String name(Colour c) => switch (c) {
  Colour.red => 'red',
  _ => 'other',
};
