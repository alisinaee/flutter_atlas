import 'package:test/test.dart';

import 'map_fixture.dart';

const String _repository = '''
class UserRepository {
  UserRepository(this.client);
  final http.Client client;
  Future<void> block(String id) async {
    await client.post(Uri.parse('https://api.test/block'));
  }
  Future<void> load() async {
    await client.get(Uri.parse('https://api.test/user'));
  }
}
''';

Map<String, Object?> _app(String source) => mapOfProject({
  'pubspec.yaml': 'name: demo\ndependencies:\n  http: any\n',
  'lib/main.dart':
      '''
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
$_repository
$source
void main() => runApp(MaterialApp(home: UserPage()));
''',
});

/// What starts the request to [path], as `class callback condition`.
List<String> _starts(Map<String, Object?> map, String path) => [
  for (final api in listOf(map, 'api'))
    if ('${api['u']}'.endsWith(path))
      for (final use in (api['by'] as List?) ?? const [])
        '${(use as Map)['c']} ${use['on']} ${use['if']}',
];

String _page(String button) =>
    '''
class UserPage extends StatelessWidget {
  UserPage({super.key, required this.blocked});
  final bool blocked;
  final UserRepository repository = UserRepository(http.Client());
  @override
  Widget build(BuildContext context) => Scaffold(body: $button);
}
''';

void main() {
  test('a button that calls a repository starts its request', () {
    final map = _app(
      _page(
        'TextButton(onPressed: () => repository.block("1"), child: Text("Block"))',
      ),
    );
    expect(_starts(map, '/block'), ['UserPage TextButton.onPressed null']);
    final use = (listOf(map, 'api').first['by'] as List).single as Map;
    expect(use['txt'], 'Block');
    expect(use['f'], 'lib/main.dart');
  });

  test('a method handed over without a call starts the request too', () {
    final map = _app(
      _page('RefreshIndicator(onRefresh: repository.load, child: Text("x"))'),
    );
    expect(_starts(map, '/user'), ['UserPage RefreshIndicator.onRefresh null']);
  });

  test('a service in between is followed to the widget', () {
    final map = _app('''
class UserService {
  UserService(this.repository);
  final UserRepository repository;
  Future<void> hide(String id) => repository.block(id);
}
class UserPage extends StatelessWidget {
  UserPage({super.key});
  final UserService service = UserService(UserRepository(http.Client()));
  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: () => service.hide("1"), child: Text("Hide"));
}
''');
    expect(_starts(map, '/block'), ['UserPage TextButton.onPressed null']);
  });

  test('a request written in the widget itself names that widget', () {
    final map = _app('''
class UserPage extends StatelessWidget {
  const UserPage({super.key});
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => http.get(Uri.parse('https://api.test/ping')),
    child: Text('Ping'),
  );
}
''');
    expect(_starts(map, '/ping'), ['UserPage TextButton.onPressed null']);
  });

  test('a request written in a provider names the provider', () {
    final map = _app('''
final pingProvider = FutureProvider((ref) => http.get(Uri.parse('https://api.test/ping')));
${_page('Text("x")')}
''');
    expect(_starts(map, '/ping'), ['pingProvider null null']);
  });

  test('a request nobody starts has no entry', () {
    final map = _app(_page('Text("x")'));
    expect(_starts(map, '/block'), isEmpty);
  });

  test('a method of the same name on another class is not a start', () {
    final map = _app('''
class Wall { void block(String id) {} }
${_page('TextButton(onPressed: () => Wall().block("1"), child: Text("Block"))')}
''');
    expect(_starts(map, '/block'), isEmpty);
  });
}
