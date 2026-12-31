import 'dart:async';
import 'dart:io';

const String _eventsPath = '/events';

const String _reloadScript =
    '<script>new EventSource("$_eventsPath")'
    '.addEventListener("reload",function(){location.reload();});</script>';

const String _servedPolicy =
    "default-src 'none'; style-src 'unsafe-inline'; "
    "script-src 'unsafe-inline'; img-src data:; connect-src 'self';";

/// Turns a saved report into the live page: it may only talk to this server,
/// and reloads when told to.
String livePage(String html) {
  final withPolicy = html.replaceFirst(
    RegExp(r'<meta http-equiv="Content-Security-Policy" content="[^"]*">'),
    '<meta http-equiv="Content-Security-Policy" content="$_servedPolicy">',
  );
  final end = withPolicy.lastIndexOf('</body>');
  return end < 0
      ? '$withPolicy$_reloadScript'
      : withPolicy.replaceRange(end, end, _reloadScript);
}

/// Serves one report page on the loopback address.
class ReportServer {
  ReportServer._(this._server, this._page) {
    _server.listen(_handle);
  }

  /// Starts serving [html]; port 0 picks a free one.
  static Future<ReportServer> start(String html, {int port = 0}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    return ReportServer._(server, livePage(html));
  }

  final HttpServer _server;

  /// Open event streams, each with the end of its last write.
  final Map<HttpResponse, Future<void>> _listeners = {};
  String _page;

  int get port => _server.port;

  Uri get url => Uri.parse('http://127.0.0.1:$port/');

  /// Replaces the page and tells open tabs to reload.
  void update(String html) {
    _page = livePage(html);
    for (final listener in _listeners.keys.toList()) {
      _send(listener, 'event: reload\ndata: 1\n\n');
    }
  }

  Future<void> close() async => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Cache-Control', 'no-store')
      ..set('Referrer-Policy', 'no-referrer');

    // A foreign Host name means a web page is trying to reach us through DNS.
    if (!_isLocalHost(request.headers.value(HttpHeaders.hostHeader))) {
      return _finish(response, HttpStatus.forbidden, 'Forbidden host.');
    }
    if (request.method != 'GET') {
      response.headers.set(HttpHeaders.allowHeader, 'GET');
      return _finish(response, HttpStatus.methodNotAllowed, 'Only GET.');
    }
    switch (request.uri.path) {
      case '/':
        response.headers
          ..contentType = ContentType.html
          ..set('Content-Security-Policy', _servedPolicy);
        response.write(_page);
        await response.close();
      case _eventsPath:
        response
          ..bufferOutput = false
          ..headers.contentType = ContentType(
            'text',
            'event-stream',
            charset: 'utf-8',
          );
        _listeners[response] = Future.value();
        unawaited(
          response.done.whenComplete(() => _listeners.remove(response)),
        );
        _send(response, 'retry: 1000\n\n');
      default:
        return _finish(response, HttpStatus.notFound, 'Not found.');
    }
  }

  bool _isLocalHost(String? host) {
    if (host == null) return false;
    return const [
      'localhost',
      '127.0.0.1',
    ].any((name) => host == name || host == '$name:$port');
  }

  Future<void> _finish(HttpResponse response, int status, String text) async {
    response
      ..statusCode = status
      ..write(text);
    await response.close();
  }

  /// Writes [event] after the writes before it: a response refuses a write
  /// while it is still flushing. A stream that fails is dropped.
  void _send(HttpResponse response, String event) {
    final previous = _listeners[response];
    if (previous == null) return;
    _listeners[response] = previous
        .then((_) {
          // An earlier write failed, or the page was closed.
          if (!_listeners.containsKey(response)) return null;
          response.write(event);
          return response.flush();
        })
        .then<void>(
          (_) {},
          onError: (_) {
            _listeners.remove(response);
          },
        );
  }
}
