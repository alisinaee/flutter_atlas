import 'package:house_kit/house_kit.dart';

class SessionStore {
  SessionStore(this.kv);

  final AppKv kv;

  Future<void> save(String token) => kv.write('token', token);

  Future<String?> token() => kv.read('token');

  Future<void> clear() async {
    await AppKv.instance.delete('token');
  }

  void defaults(AppKv? other) {
    other
      ?..write('theme', 'dark')
      ..write('locale', 'en');
  }

  void seen() => rememberFlag('seen_intro', true);

  Future<void> stamp() => AppKv.write('opened_at', 1);
}
