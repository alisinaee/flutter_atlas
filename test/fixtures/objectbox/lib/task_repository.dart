import 'package:objectbox/objectbox.dart';

import 'task.dart';

class TaskRepository {
  TaskRepository(this.store) : _box = store.box<Task>();

  final Store store;
  final Box<Task> _box;

  static Store? opened;

  int save(Task task) => _box.put(task);

  Task? find(int id) => _box.get(id);

  bool remove(int id) => _box.remove(id);

  List<Task> open() => _box.query().build().find();

  void saveAll(List<Task> tasks) {
    final box = store.box<Task>();
    box.putMany(tasks);
  }
}

Store openBoxes() => TaskRepository.opened!;
