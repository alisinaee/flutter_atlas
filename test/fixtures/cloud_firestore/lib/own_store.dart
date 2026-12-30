/// Names that look like Firestore but are the project's own.
class Collection {
  Collection doc(String id) => this;
  void get() {}
  void delete() {}
}

class FirebaseFirestore {
  static final FirebaseFirestore instance = FirebaseFirestore();
  Collection collection(String name) => Collection();
}

void readOwn() {
  FirebaseFirestore.instance.collection('fake').doc('1').get();
  final Collection users = Collection();
  users.delete();
}
