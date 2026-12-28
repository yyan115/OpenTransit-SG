void read() {
  try {
    print('a');
  } on StateError {
    print('b');
  }
}
