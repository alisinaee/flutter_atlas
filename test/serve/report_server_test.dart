import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/serve/report_server.dart';
import 'package:flutter_atlas/src/serve/source_watcher.dart';
import 'package:test/test.dart';

import '../scan/fixture.dart';

const String _page =
    '<meta http-equiv="Content-Security-Policy" content="default-src \'none\';">'
    '<body>one</body>';

void main() {
  late ReportServer server;
  late HttpClient client;

  setUp(() async {
    server = await ReportServer.start(_page);
    client = HttpClient();
  });
  tearDown(() async {
    client.close(force: true);
    await server.close();
  });

  Future<HttpClientResponse> send({
    String method = 'GET',
    String path = '/',
    String? host,
  }) async {
    final request = await client.openUrl(method, server.url.resolve(path));
    if (host != null) request.headers.set(HttpHeaders.hostHeader, host);
    return request.close();
  }

  test('serves the page with a policy for the event stream only', () async {
    final response = await send();
    final body = await utf8.decodeStream(response);
    final policy = response.headers.value('content-security-policy');
    expect(policy, contains("default-src 'none'"));
    expect(policy, contains("connect-src 'self'"));
    expect(body, contains("connect-src 'self'"));
    expect(body, contains('new EventSource("/events")'));
  });

  test('refuses other hosts, other methods and other paths', () async {
    expect((await send(host: 'evil.example')).statusCode, 403);
    expect((await send(host: 'localhost.evil.example')).statusCode, 403);
    expect((await send(host: 'localhost:${server.port}')).statusCode, 200);
    expect((await send(method: 'POST')).statusCode, 405);
    expect((await send(path: '/pubspec.yaml')).statusCode, 404);
  });

  test('tells open pages to reload', () async {
    final response = await send(path: '/events');
    final events = StreamIterator(response.transform(utf8.decoder));
    expect(await events.moveNext(), isTrue);
    server.update('<body>two</body>');
    var received = events.current;
    while (!received.contains('event: reload')) {
      expect(await events.moveNext(), isTrue);
      received += events.current;
    }
    expect(await utf8.decodeStream(await send()), contains('two'));
    await events.cancel();
  });

  test('keeps telling a page to reload after two quick changes', () async {
    final response = await send(path: '/events');
    final done = Completer<void>();
    var received = '';
    final events = response.transform(utf8.decoder).listen((text) {
      received += text;
      if ('event: reload'.allMatches(received).length == 3) done.complete();
    });
    server
      ..update('<body>two</body>')
      ..update('<body>three</body>')
      ..update('<body>four</body>');
    await done.future.timeout(const Duration(seconds: 5));
    await events.cancel();
  });

  test('the watcher reports one change once it settles', () async {
    final fixture = Fixture.app();
    addTearDown(fixture.dispose);
    final changed = Completer<void>();
    var calls = 0;
    final watcher = SourceWatcher(fixture.root, () async {
      calls++;
      changed.complete();
    }, interval: const Duration(milliseconds: 50))..start();
    addTearDown(watcher.stop);
    fixture.write('lib/new.dart', 'class New {}\n');
    await changed.future.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(calls, 1);
  });
}
