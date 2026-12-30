/// A project `Signal` and `signal`, without the package.
class Signal {
  int value = 0;
}

Signal signal(int value) => Signal();

final own = signal(1);

class OwnStore {
  final items = signal(0);

  void add() {
    items.value++;
  }
}

void useOwn() {
  own.value = 2;
  OwnStore().add();
}
