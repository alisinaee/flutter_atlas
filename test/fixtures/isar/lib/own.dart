/// The project's own types with the same names.
class Isar {
  final Collection notes = Collection();
}

class Collection {
  void put(Object value) {}
  void get(int id) {}
}

void useOwn() {
  final Isar isar = Isar();
  isar.notes.put('x');
}
