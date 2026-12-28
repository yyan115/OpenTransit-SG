void wait(bool Function() done) {
  while (!done()) {}
}
