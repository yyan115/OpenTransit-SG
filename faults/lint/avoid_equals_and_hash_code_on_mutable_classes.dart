class Box {
  int size = 0;

  @override
  bool operator ==(Object other) => other is Box && other.size == size;

  @override
  int get hashCode => size;
}
