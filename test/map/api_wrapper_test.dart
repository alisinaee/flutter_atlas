import 'package:test/test.dart';

import 'map_fixture.dart';

const _enumClient = '''
import 'package:dio/dio.dart';

enum Verb {
  get('GET'),
  post('POST');

  final String word;
  const Verb(this.word);
}

enum Release {
  first('v1/'),
  second('v2/');

  final String prefix;
  const Release(this.prefix);
}

enum Call {
  profile(path: 'user/profile', verb: Verb.get),
  pay(path: 'wallet/pay/', verb: Verb.post, release: Release.second);

  final String path;
  final Verb verb;
  final Release release;
  const Call({
    required this.path,
    required this.verb,
    this.release = Release.first,
  });
}

class Client {
  Future<void> send({required Call api, String? id}) async {
    final Dio dio = Dio();
    dio.options.baseUrl = hostName();
    dio.options.baseUrl += api.release.prefix;
    dio.options.method = api.verb.word;
    String path = api.path;
    if (id != null) {
      if (!path.endsWith('/')) {
        path += '/';
      }
      path += id;
    }
    await dio.request(path);
  }
}
''';

const _addresses = '''
import 'package:dio/dio.dart';

abstract class Addresses {
  String get items;
}

class LiveAddresses implements Addresses {
  String get items => '\${host()}\${prefix}items';
  static const prefix = 'shop/';
}

class Gateway {
  Gateway(this.factory);
  final Factory factory;

  Future<void> getRequest({required String endpoint}) =>
      _go(endpoint: endpoint, method: 'GET');

  Future<void> _go({required String endpoint, required String method}) async {
    Dio? dio;
    dio = factory.configure(method: method);
    await dio.request(endpoint);
  }
}
''';

List<String> _calls(Map<String, String> files) {
  final map = mapOfProject(files);
  return [for (final c in listOf(map, 'api')) '${c['v']} ${c['u']}'];
}

void main() {
  test('an endpoint table is resolved at every call site', () {
    final calls = _calls({
      'lib/client.dart': _enumClient,
      'lib/main.dart': '''
import 'client.dart';

Future<void> forward(Client client, Call api) => client.send(api: api);

void main() {
  final client = Client();
  client.send(api: Call.profile);
  client.send(api: Call.pay, id: '7');
  forward(client, Call.pay);
}
''',
    });

    expect(
      calls,
      unorderedEquals([
        'GET {base}v1/user/profile',
        'POST {base}v2/wallet/pay/7',
        'POST {base}v2/wallet/pay/',
      ]),
    );
  });

  test('a getter table behind an interface names the endpoint', () {
    final calls = _calls({
      'lib/net.dart': _addresses,
      'lib/main.dart': '''
import 'net.dart';

class Source {
  Source(this.gateway, this.addresses);
  final Gateway gateway;
  final Addresses addresses;

  Future<void> load() => gateway.getRequest(endpoint: addresses.items);
}

void main() {}
''',
    });

    expect(calls, ['GET {base}shop/items']);
  });

  test('a forwarding wrapper that nothing calls is not a request', () {
    final calls = _calls({
      'lib/main.dart': '''
import 'package:dio/dio.dart';

class Remote {
  final Dio dio = Dio();
  Future<void> get(String url) => send('GET', url);
  Future<void> put(String url) => send('PUT', url);
  Future<void> send(String method, String url) =>
      dio.request(url, options: Options(method: method));
}

void main() => Remote().get('items');
''',
    });

    expect(calls, ['GET items']);
  });

  test('a wrapper of a bare path is not listed beside its callers', () {
    final calls = _calls({
      'lib/main.dart': '''
import 'package:dio/dio.dart';

class Remote {
  final Dio dio = Dio();
  Future<void> items() => _get('items');
  Future<void> other(String path) => _get(path);
  Future<void> _get(String path) => dio.get(path);
}

void main() {
  Remote().items();
  Remote().other(Uri.base.query);
}
''',
    });

    expect(calls, contains('GET items'));
    expect(calls.length, 2);
  });
}
