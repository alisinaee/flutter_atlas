import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../scan/fixture.dart';

void main() {
  test(
    'mcp scans on first use and prints only protocol messages',
    () async {
      final fixture = Fixture.app();
      addTearDown(fixture.dispose);
      final process = await Process.start(Platform.resolvedExecutable, [
        'run',
        'bin/flutter_atlas.dart',
        'mcp',
        fixture.root,
      ]);
      addTearDown(process.kill);
      final answers = <Map<String, Object?>>[];
      final done = Completer<void>();
      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final message = jsonDecode(line) as Map<String, Object?>;
            if (message['id'] != null) answers.add(message);
            if (message['id'] == 2) done.complete();
          });

      // Sent together: the tool call must not overtake tool registration.
      for (final message in [
        {
          'id': 1,
          'method': 'initialize',
          'params': {
            'protocolVersion': '2025-06-18',
            'capabilities': <String, Object?>{},
            'clientInfo': {'name': 'test', 'version': '1'},
          },
        },
        {'method': 'notifications/initialized'},
        {
          'id': 2,
          'method': 'tools/call',
          'params': {'name': 'overview', 'arguments': <String, Object?>{}},
        },
      ]) {
        process.stdin.writeln(jsonEncode({'jsonrpc': '2.0', ...message}));
      }
      await done.future;

      final result = answers.last['result']! as Map<String, Object?>;
      expect(result['isError'], isNot(true));
      expect(jsonEncode(result), contains('tiny'));
      expect(
        File(fixture.path('.flutter_atlas/atlas.json')).existsSync(),
        true,
      );
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
