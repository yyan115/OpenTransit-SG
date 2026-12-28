class Box {
  const Box(this.size);
  final int size;

  @override
  bool operator ==(Object other) => other is Box && other.size == size;
}
