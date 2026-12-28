class Builder {
  int size = 0;

  Builder grow() {
    size++;
    return this;
  }
}
