import 'package:cloud_firestore/cloud_firestore.dart';

import 'user.dart';

class UserRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _config = FirebaseFirestore.instance.collection('config');

  CollectionReference<User> get _users => _db.collection('users').withConverter<User>(
        fromFirestore: (snap, _) => User.fromJson(snap.data()!),
        toFirestore: (user, _) => user.toJson(),
      );

  DocumentReference<User> _user(String id) => _users.doc(id);

  Future<void> create(User user) async {
    await _users.add(user);
  }

  Future<User?> find(String id) async => (await _user(id).get()).data();

  Stream<QuerySnapshot> watchPosts(String id) {
    final posts = _db.collection('users').doc(id).collection('posts');
    var query = posts.orderBy('createdAt');
    query = query.limit(10);
    return query.snapshots();
  }

  Future<void> save(String id, User user) => _user(id).set(user);

  Future<void> rename(String id, String name) async {
    final batch = _db.batch();
    batch.update(_db.collection('users').doc(id), {'name': name});
    batch.set(_config.doc('audit'), {'renamed': id});
    await batch.commit();
  }

  Future<void> remove(String id) async {
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(_config.doc('app'));
      transaction.delete(_users.doc(id));
      return snapshot;
    });
  }

  Future<void> wipe(String table, String id) =>
      _db.collection(table).doc(id).delete();

  Future<int> total() async => (await _db.collection('users').count().get()).count!;

  Future<void> anywhere() => _db.collectionGroup('posts').get();
}

Future<void> touch(Transaction transaction, DocumentReference ref) async =>
    transaction.update(ref, {'seen': true});
