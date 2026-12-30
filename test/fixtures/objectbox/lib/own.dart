/// A project class that only shares its name with ObjectBox's.
class Store {
  Crate<T> box<T>() => Crate<T>();
}

class Crate<T> {
  void put(T value) {}
  T? get(int id) => null;
}

void useOwn() {
  final Store store = Store();
  store.box<String>().put('x');
  store.box<String>().get(1);
}
