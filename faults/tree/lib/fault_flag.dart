class Switch {
  const Switch(bool on, int level) : state = on && level > 0;

  final bool state;
}
