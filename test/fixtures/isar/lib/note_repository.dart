import 'package:isar/isar.dart';

import 'note.dart';

class NoteRepository {
  NoteRepository(this.isar);

  final Isar isar;

  static Future<NoteRepository> open() async =>
      NoteRepository(await Isar.open([NoteSchema], directory: '.'));

  Future<void> save(Note note) => isar.writeTxn(() => isar.notes.put(note));

  Future<Note?> find(int id) => isar.notes.get(id);

  Future<List<Note>> all() => isar.notes.where().findAll();

  Future<void> remove(int id) async {
    final notes = isar.collection<Note>();
    await isar.writeTxn(() async {
      await notes.delete(id);
    });
  }

  Future<void> importAll(IsarCollection<Tag> tags, List<Tag> values) =>
      tags.putAll(values);
}
