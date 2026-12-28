void run() {
  try {
    print('a');
  } on Exception catch (e) {
    print('b');
    throw e;
  }
}
