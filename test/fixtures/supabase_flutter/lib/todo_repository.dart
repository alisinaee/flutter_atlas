import 'package:supabase_flutter/supabase_flutter.dart';

final supabase = Supabase.instance.client;

class TodoRepository {
  TodoRepository(this._client);

  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> all() =>
      supabase.from('todos').select().order('id');

  Future<void> add(String title) async {
    await _client.from('todos').insert({'title': title});
  }

  Future<void> put(Map<String, dynamic> todo) =>
      Supabase.instance.client.from('todos').upsert(todo);

  Future<void> done(int id) async {
    final todos = _client.from('todos');
    await todos.update({'done': true}).eq('id', id);
  }

  Future<void> remove(int id) => _client.from('todos').delete().eq('id', id);

  Stream<List<Map<String, dynamic>>> watch() =>
      _client.from('todos').stream(primaryKey: ['id']);

  Future<int> count() => _client.rpc('todo_count', params: {'open': true});

  Future<void> attach(String path, Object file) =>
      _client.storage.from('attachments').upload(path, file);

  Future<void> signIn(String email, String password) =>
      supabase.auth.signInWithPassword(email: email, password: password);

  Future<void> notify() => _client.functions.invoke('send-mail');

  Future<List<Map<String, dynamic>>> any(String table) =>
      _client.from(table).select();
}
