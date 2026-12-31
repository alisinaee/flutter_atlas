/// Outbound requests: package:http, Dio, dart:io, GetConnect, Retrofit,
/// Chopper, GraphQL, Firebase Functions and WebSockets.
///
/// A client is recognised by its type. Where the path is a parameter of a
/// project wrapper, the request is reported at the callers that give it.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'adapter_match.dart';
import 'backend_calls.dart';
import 'ir_types.dart';
import 'lifting.dart';
import 'sinks.dart';
import 'symbol_index.dart';

/// A unique key identifying an API call site `(className, methodName, line)`.
typedef ApiSiteKey = (String, String, int);

/// A detected outbound HTTP or WebSocket call.
class ApiCall {
  const ApiCall({
    required this.verb,
    required this.url,
    required this.className,
    required this.methodName,
    required this.file,
    required this.line,
    required this.returnType,
    required this.bodyKeys,
    required this.bodySnippet,
    required this.hasAuthHeader,
    required this.statusChecks,
    required this.throws,
    required this.params,
    this.urlKnown = true,
    this.queryParams = const {},
    this.headers = const {},
    this.requestType,
    this.responseType,
    this.methodParams = const [],
  });

  final String verb;
  final String? url;

  /// Whether the source spells out the path; otherwise [url] is the expression.
  final bool urlKnown;
  final String className;
  final String methodName;
  final String file;
  final int line;
  final String? returnType;
  final List<String> bodyKeys;
  final String bodySnippet;
  final bool hasAuthHeader;
  final List<String> statusChecks;
  final List<String> throws;
  final String? params;
  final Map<String, String> queryParams;
  final Map<String, String> headers;
  final String? requestType;
  final String? responseType;
  final List<(String, String)> methodParams;
}

const Set<String> _verbs = {'get', 'post', 'put', 'patch', 'delete', 'head'};

const Map<String, Set<String>> _clientMethods = {
  'Client': {..._verbs, 'read', 'readBytes'},
  'BaseClient': {..._verbs, 'read', 'readBytes'},
  'Dio': {
    ..._verbs, 'getUri', 'postUri', 'putUri', 'patchUri', 'deleteUri', //
    'headUri', 'request', 'requestUri', 'download', 'downloadUri',
  },
  'HttpClient': {
    ..._verbs, 'getUrl', 'postUrl', 'putUrl', 'patchUrl', 'deleteUrl', //
    'headUrl', 'open', 'openUrl',
  },
  'GetConnect': {..._verbs, 'request'},
};

const Set<String> _httpPackages = {
  'http', 'dio', 'http_interceptor', 'retry', 'cronet_http', 'fresh_dio', //
};

const Set<String> _retrofit = {
  'GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', //
};
const Set<String> _chopper = {
  'Get', 'Post', 'Put', 'Patch', 'Delete', 'Head', //
};

/// One request found in the source, before wrappers are followed.
class _Request {
  _Request({
    this.verb,
    this.verbExpression,
    this.url,
    this.urlText,
    this.base = const [],
    this.address,
    this.body,
  });

  /// The whole address, for requests that are not built from a URL.
  final Text Function(Env env)? address;

  /// The data the request sends, when the call does not say it itself.
  final Expression? body;

  /// Assignments that build the client's base URL.
  final List<AssignmentExpression> base;

  final String? verb;
  final Expression? verbExpression;
  final Expression? url;
  final String? urlText;
}

typedef _Value = ({String verb, Text url, Set<AstNode> needs});

/// Scans the project for outbound API calls.
///
/// [claimed] collects the nodes the requests are reported at, [sites] the
/// request each of them stands for.
Map<ApiSiteKey, ApiCall> extractApiCalls(
  SymbolIndex index,
  Analysis analysis, {
  AdapterMatcher? adapters,
  Set<AstNode>? claimed,
  Map<AstNode, ApiSiteKey>? sites,
}) {
  final matcher = adapters ?? AdapterMatcher(analysis);
  final calls = <ApiSiteKey, ApiCall>{};

  void record(
    Expression site,
    String verb,
    Text url,
    Call? sink, {
    Expression? configuredBody,
    Expression? configuredQuery,
  }) {
    claimed?.add(site);
    final owner = ownerOf(analysis, index, site);
    final line = analysis.project.lineOf(site);
    final siteCall = analysis.calls.callAt(site);
    final bodyExpr =
        configuredBody ??
        siteCall?.named('body') ??
        siteCall?.named('data') ??
        sink?.named('body') ??
        sink?.named('data') ??
        _positionalBodyArg(siteCall, verb, index);
    final body = bodyExpr?.toSource() ?? '';
    final headersMap = <String, String>{
      ..._extractHeaderMap(sink?.named('headers'), analysis),
      ..._extractHeaderMap(
        _optionsHeaders(sink?.named('options'), analysis),
        analysis,
      ),
      ..._extractHeaderMap(siteCall?.named('headers'), analysis),
      ..._extractHeaderMap(
        _optionsHeaders(siteCall?.named('options'), analysis),
        analysis,
      ),
    };
    final rawHeaderText =
        '${sink?.named('headers')?.toSource()} '
        '${sink?.named('options')?.toSource()} '
        '${siteCall?.named('headers')?.toSource()} '
        '${siteCall?.named('options')?.toSource()}';
    final hasAuth =
        _authHeaderPattern.hasMatch(rawHeaderText) ||
        headersMap.keys.any(_authHeaderPattern.hasMatch);
    final queryParams = _extractQueryParams(
      url.text,
      siteCall,
      sink,
      owner.function?.parameters,
      configuredQuery,
    );
    final methodParams = _extractMethodParams(owner.function?.parameters);
    final requestType = _inferRequestType(
      bodyExpr: bodyExpr,
      bodySource: body,
      verb: verb,
      methodParams: methodParams,
      parameters: owner.function?.parameters,
      index: index,
    );
    final bodyKeys = _extractBodyKeys(body, requestType, index);
    final returnType = owner.function?.returnType?.toString();
    final responseType = _inferResponseType(
      siteCall: siteCall,
      returnType: returnType,
      index: index,
    );
    final tail = [
      for (final m in index.classes[owner.cls]?.methods ?? const <IrMethod>[])
        if (m.name == owner.method)
          for (final op in m.ops)
            if (op.line >= line) op,
    ];
    var key = (owner.cls, owner.method, line);
    // Several requests on one line, or one line reached with two paths.
    while (calls[key] != null) {
      if (calls[key]!.url == url.text && calls[key]!.verb == verb) return;
      key = (key.$1, '${key.$2} ', line);
    }
    sites?[site] = key;
    calls[key] = ApiCall(
      verb: verb,
      url: url.text,
      urlKnown: url.significant,
      className: owner.cls,
      methodName: owner.method,
      file: analysis.project.unitOf(site).path,
      line: line,
      returnType: returnType,
      bodyKeys: bodyKeys,
      bodySnippet: takePrefix(body, 220),
      hasAuthHeader: hasAuth,
      statusChecks: ({
        for (final op in tail)
          if (op.name == '#status' && op.stringLiteral != null)
            op.stringLiteral!,
      }.toList()..sort()),
      throws: [
        for (final op in tail)
          if (op.name == '#throw' && op.stringLiteral != null)
            op.stringLiteral!,
      ],
      params: owner.function?.parameters?.toSource(),
      queryParams: queryParams,
      headers: headersMap,
      requestType: requestType,
      responseType: responseType,
      methodParams: methodParams,
    );
  }

  final shipped = analysis.project.reachableFromMain();
  for (final call in analysis.calls.calls) {
    if (!shipped.contains(call.unit) ||
        analysis.project.isGenerated(call.unit)) {
      continue;
    }
    // A request inside an adapted helper is told by the helper's callers.
    if (matcher.inApiHelper(call.node)) continue;
    final adapter = matcher.api(call);
    final request = adapter == null
        ? _backend(analysis, call) ?? _requestOf(analysis, call)
        : _adaptedRequest(call, adapter, matcher);
    if (request == null) continue;
    final uses = follow<_Value>(
      analysis,
      call.node,
      evaluate: (env) => _evaluate(analysis, request, env),
      needs: (v) => v.needs,
      concrete: (v) =>
          v.url.significant &&
          // A query alone says nothing about which endpoint it is.
          !_queryOnly(v.url) &&
          (v.verb != '?' || v.needs.isEmpty),
      improves: (caller, own) => _words(caller.url) > _words(own.url),
      dropUncalled: true,
      bare: (v) => v.url.text.replaceAll(_hole, '').isEmpty,
      silent: (v) => v.url.text.isEmpty,
      // A private helper's run-time URL is one request, not one per use.
      runtimeAtSink:
          analysis.project.enclosingFunction(call.node)?.name.startsWith('_') ??
          false,
      opaque: matcher.inApiHelper,
    );
    // An interceptor sending the failed request again is not a new one.
    if (_replays(analysis, call)) continue;
    for (final use in uses) {
      final verb = use.value.verb == '?' ? 'HTTP' : use.value.verb;
      record(
        use.site,
        verb,
        use.value.url,
        call,
        configuredBody: matcher.argument(call, adapter?.body) ?? request.body,
        configuredQuery: matcher.argument(call, adapter?.query),
      );
    }
  }
  _annotated(analysis, record);
  return calls;
}

final RegExp _hole = RegExp(r'\{[^{}]*\}');

bool _queryOnly(Text url) =>
    url.text.replaceAll(_hole, '').startsWith(RegExp('[?&]'));

bool _replays(Analysis analysis, Call call) {
  final cls = analysis.project.enclosingClass(call.node);
  return cls != null &&
      analysis.project
          .supertypes(cls.name)
          .any((type) => type.endsWith('Interceptor')) &&
      RegExp(
        r'\b(request|requestOptions)\.path\b',
      ).hasMatch(call.node.toSource());
}

/// [path] after a client's base URL; a base known only at run time is shown
/// as `{base}`.
Text _underBase(Text base, Text path) {
  final host = _runtimeHost.firstMatch(base.text);
  final text = host == null
      ? base.text
      : '{base}${base.text.substring(host.end)}';
  return Text(
    '$text${path.text}',
    literal: '${base.literal}${path.literal}',
    needs: {...base.needs, ...path.needs},
  );
}

final RegExp _runtimeHost = RegExp(r'^\{[^{}]*(\([^{}]*\))?[^{}]*\}');

/// A leading hole that names a host, followed by a path.
final RegExp _namedHost = RegExp(
  r'^\{[^{}]*([Bb]ase|[Hh]ost)[^{}]*(\([^{}]*\))?[^{}]*\}(?=.)',
);

String? _verbName(Text value) {
  final name = value.literal.split('.').last.toLowerCase();
  return _verbs.contains(name) ? name.toUpperCase() : null;
}

/// How much of a path is spelled out, not counting ids.
int _words(Text url) => _letter.allMatches(url.literal).length;

final RegExp _letter = RegExp('[A-Za-z]');

/// An SDK call to a hosted backend.
_Request? _backend(Analysis analysis, Call call) {
  final found = backendRequestOf(analysis, call);
  return found == null
      ? null
      : _Request(verb: found.verb, address: found.address, body: found.body);
}

_Value _evaluate(Analysis analysis, _Request request, Env env) {
  final address = request.address;
  if (address != null) {
    final url = address(env);
    return (verb: request.verb!, url: url, needs: url.needs);
  }
  final written = request.urlText ?? '';
  var url = request.url == null
      ? (written.startsWith('{') ? Text(written) : Text.fixed(written))
      : analysis.evaluator.text(request.url!, env);
  if (request.base.isNotEmpty && !url.text.startsWith('http')) {
    final base = analysis.evaluator.apply(
      request.base,
      const Text.fixed(''),
      env,
    );
    url = _underBase(base, url);
  }
  final needs = {...url.needs};
  final origin = _namedHost.firstMatch(url.text);
  if (origin != null) {
    url = Text(
      '{base}${url.text.substring(origin.end)}',
      literal: url.literal,
      needs: url.needs,
    );
  }
  var verb = request.verb;
  if (verb == null) {
    final expression = request.verbExpression;
    final value = expression == null
        ? null
        : analysis.evaluator.text(expression, env);
    if (value != null) needs.addAll(value.needs);
    verb = value == null ? null : _verbName(value);
    // `method.value`: the enum constant names the method even when the getter
    // that spells it cannot be read.
    final constant = switch (expression) {
      PrefixedIdentifier() => expression.prefix,
      PropertyAccess() => expression.target,
      _ => null,
    };
    if (verb == null && constant != null) {
      final named = analysis.evaluator.text(constant, env);
      needs.addAll(named.needs);
      verb = _verbName(named);
    }
    verb ??= '?';
  }
  return (verb: verb, url: url, needs: needs);
}

/// The request a configured client call sends.
_Request _adaptedRequest(
  Call call,
  ApiAdapter adapter,
  AdapterMatcher matcher,
) {
  final path = matcher.argument(call, adapter.path);
  return _Request(
    verb: adapter.method,
    verbExpression: matcher.argument(call, adapter.methodArg),
    url: path,
    // A call without the configured argument still is a request.
    urlText: path == null ? '{${adapter.path}}' : null,
  );
}

/// The request [call] sends, or `null` when it is something else.
_Request? _requestOf(Analysis analysis, Call call) {
  final project = analysis.project;
  final name = call.name;

  final constructed = call.constructed;
  if (constructed != null) {
    final ownClass = project.classNamed(constructed) != null;
    if (!ownClass &&
        const {
          'Request', 'MultipartRequest', 'StreamedRequest', //
          'AbortableRequest', 'AbortableMultipartRequest',
        }.contains(constructed) &&
        call.positional.length >= 2 &&
        call.unit.importsPackage('http')) {
      return _Request(verbExpression: call.at(0), url: call.at(1));
    }
    if (const {
      'QueryOptions', 'WatchQueryOptions', 'MutationOptions', //
      'SubscriptionOptions',
    }.contains(constructed)) {
      return _graphql(analysis, call, constructed);
    }
    return null;
  }

  final receiver = receiverOf(call);
  final receiverName = receiver?.toSource();
  if (name == 'connect' &&
      const {
        'WebSocketChannel',
        'IOWebSocketChannel',
        'WebSocket',
      }.contains(receiverName)) {
    return _Request(verb: 'WS', url: call.at(0));
  }
  if (name == 'httpsCallable' && call.at(0) != null) {
    return _Request(verb: 'CALL', url: call.at(0));
  }
  if (!_clientMethods.values.any((m) => m.contains(name))) return null;

  final node = call.node as MethodInvocation;
  final prefix = node.realTarget;
  final topLevel =
      receiver == null &&
      prefix is SimpleIdentifier &&
      call.unit.prefixes.contains(prefix.name);
  if (topLevel) {
    // `http.get(uri)` with `import 'package:http/http.dart' as http`.
    return call.unit.importsPackage('http') &&
            _clientMethods['Client']!.contains(name)
        ? _Request(
            verb: name.startsWith('read') ? 'GET' : name.toUpperCase(),
            url: call.at(0),
          )
        : null;
  }

  var type = receiverType(analysis, call);
  if (type == null) {
    // Only a receiver that is evidently a client, in a file that uses one.
    final looks =
        receiverName != null &&
        _clientName.hasMatch(receiverName) &&
        _httpPackages.any(call.unit.importsPackage);
    if (!looks) return null;
    type = receiverName.toLowerCase().contains('dio') ? 'Dio' : 'Client';
  }
  final supers = project.supertypes(type);
  String? client;
  for (final candidate in _clientMethods.keys) {
    if (supers.contains(candidate) &&
        _clientMethods[candidate]!.contains(name)) {
      client = candidate;
      break;
    }
  }
  // A project class of the same name is not the package's client.
  if (client == null || project.classNamed(client) != null) return null;
  return _clientRequest(analysis, call, client);
}

_Request? _clientRequest(Analysis analysis, Call call, String client) {
  final name = call.name;
  if (client == 'HttpClient') {
    if (name == 'open') {
      return _Request(verbExpression: call.at(0), url: call.at(3));
    }
    if (name == 'openUrl') {
      return _Request(verbExpression: call.at(0), url: call.at(1));
    }
    if (name.endsWith('Url')) {
      return _Request(
        verb: name.substring(0, name.length - 3).toUpperCase(),
        url: call.at(0),
      );
    }
    final path = call.at(2);
    return path == null ? null : _Request(verb: name.toUpperCase(), url: path);
  }
  final url = call.at(0);
  if (url == null) return null;
  if (name == 'request' || name == 'requestUri') {
    final method = client == 'GetConnect'
        ? call.at(1)
        : call.named('method') ??
              _optionsMethod(analysis, call.named('options')) ??
              _assigned(analysis, call, 'method').lastOrNull?.rightHandSide ??
              _creationMethod(analysis, call);
    return _Request(
      verbExpression: method,
      url: url,
      base: _assigned(analysis, call, 'baseUrl'),
    );
  }
  final base = client == 'Dio'
      ? _assigned(analysis, call, 'baseUrl')
      : const <AssignmentExpression>[];
  var verb = name;
  if (verb.endsWith('Uri')) verb = verb.substring(0, verb.length - 3);
  if (verb.startsWith('read') || verb == 'download') verb = 'get';
  return _Request(verb: verb.toUpperCase(), url: url, base: base);
}

/// The `method:` given to whatever built the client: `BaseOptions`, or a
/// factory of the project.
Expression? _creationMethod(Analysis analysis, Call call) {
  final client = receiverOf(call);
  if (client is! SimpleIdentifier) return null;
  final declaration = analysis.resolver.lookup(client.name, client);
  if (declaration is! LocalDeclaration) return null;
  for (final value in declaration.values) {
    final found = analysis.calls.callAt(value)?.named('method');
    if (found != null) return found;
  }
  return null;
}

/// Assignments to `client.options.[field]` made before [call].
List<AssignmentExpression> _assigned(
  Analysis analysis,
  Call call,
  String field,
) {
  final client = receiverOf(call)?.toSource();
  final body = call.node.thisOrAncestorOfType<FunctionBody>();
  if (client == null || body == null) return const [];
  return analysis.evaluator.assignmentsTo(
    '$client.options.$field',
    body,
    call.node.offset,
  );
}

/// The HTTP method inside `options:`: `Options(method: x)`, or a helper that
/// sets it.
Expression? _optionsMethod(Analysis analysis, Expression? options) {
  if (options == null) return null;
  final call = analysis.calls.callAt(options);
  if (call == null) return null;
  final direct = call.named('method');
  if (direct != null) return direct;
  for (final function in analysis.calls.targets(call)) {
    final source = function.body?.toSource() ?? '';
    final match = RegExp(r'method(?:\s*:\s*|\s*=\s*)(\w+)').firstMatch(source);
    final parameters = function.parameters?.parameters;
    if (match == null || parameters == null) continue;
    var position = 0;
    for (final p in parameters) {
      if (p.name?.lexeme == match[1]) return call.at(position);
      if (!p.isNamed) position++;
    }
  }
  return null;
}

_Request? _graphql(Analysis analysis, Call call, String options) {
  final document = call.named('document');
  if (document == null) return null;
  final parsed = analysis.calls.callAt(document);
  final source = parsed?.at(0) ?? document;
  final text = analysis.evaluator.text(source);
  final operation = RegExp(
    r'\b(?:query|mutation|subscription)\s+(\w+)',
  ).firstMatch(text.text);
  final field = RegExp(r'\{\s*(\w+)').firstMatch(text.text);
  return _Request(
    verb: options.startsWith('Mutation')
        ? 'MUTATION'
        : options.startsWith('Subscription')
        ? 'SUBSCRIPTION'
        : 'QUERY',
    urlText: operation?[1] ?? field?[1] ?? document.toSource(),
  );
}

/// Retrofit and Chopper declare a request as an annotation on an abstract
/// method.
void _annotated(
  Analysis analysis,
  void Function(Expression, String, Text, Call?) record,
) {
  for (final cls in analysis.project.allClasses) {
    final retrofit = cls.annotation('RestApi');
    final chopper = cls.annotation('ChopperApi');
    if (retrofit == null && chopper == null) continue;
    Expression? base;
    for (final a
        in (retrofit ?? chopper)!.arguments?.arguments ?? <Argument>[]) {
      if (a is NamedArgument && a.name.lexeme == 'baseUrl') {
        base = a.argumentExpression;
      }
    }
    final prefix = base == null ? '' : analysis.evaluator.text(base).text;
    for (final method in cls.methods.values) {
      for (final annotation in method.metadata) {
        final name = annotation.name.name;
        final matches = retrofit != null
            ? _retrofit.contains(name)
            : _chopper.contains(name);
        final body = method.body;
        if (!matches || body == null) continue;
        Expression? path;
        for (final a in annotation.arguments?.arguments ?? <Argument>[]) {
          if (a is! NamedArgument || a.name.lexeme == 'path') {
            path = a.argumentExpression;
          }
        }
        final own = path == null ? '' : analysis.evaluator.text(path).text;
        final url = '$prefix$own';
        record(
          path ?? annotation.name,
          name.toUpperCase(),
          Text.fixed(url),
          null,
        );
      }
    }
  }
}

final RegExp _clientName = RegExp(
  r'(dio|client|http)!?$',
  caseSensitive: false,
);
final RegExp _bodyKey = RegExp(r'''['"](\w+)['"]\s*:''');
final RegExp _authHeaderPattern = RegExp(
  r'(authorization|cookieHeader|x-api-key|bearer|\bcookie\b)',
  caseSensitive: false,
);
final RegExp _toJsonCallPattern = RegExp(
  r'\b([A-Za-z_]\w*)\.(?:toJson|toBodyJson|toMap)\s*\(',
);
final RegExp _funcToJsonPattern = RegExp(r'\b\w*ToJson\s*\(\s*([A-Za-z_]\w*)');
final RegExp _mapperRefPattern = RegExp(
  r'\b([A-Z]\w*)\.(?:fromJson|fromServerJson|fromMap|fromPick)\b',
);
final RegExp _paramCleanPattern = RegExp(
  r'^(?:@[\w.]+(?:\([^)]*\))?\s+)*(?:required\s+|covariant\s+)*',
);
final RegExp _typeNameSplitPattern = RegExp(r'^([\w<>?, .]+?)\s+(\w+)$');

const Set<String> _primitiveTypes = {
  'void',
  'dynamic',
  'Object',
  'String',
  'int',
  'double',
  'num',
  'bool',
  'Map',
  'List',
  'Set',
  'Iterable',
  'IList',
  'IMap',
  'ISet',
  'Uint8List',
  'Uri',
  'DateTime',
  'Duration',
  'Document',
  'Response',
  'Never',
  'Null',
};

const Set<String> _wrapperGenerics = {
  'Future',
  'FutureOr',
  'Stream',
  'List',
  'IList',
  'Iterable',
  'Set',
  'ISet',
  'Result',
  'ServiceResult',
  'ApiResponse',
  'Response',
  'Option',
};

Expression? _positionalBodyArg(Call? siteCall, String verb, SymbolIndex index) {
  if (siteCall == null) return null;
  if (verb != 'POST' && verb != 'PUT' && verb != 'PATCH') return null;
  if (siteCall.positional.length < 2) return null;
  final candidate = siteCall.positional[1];
  if (candidate is InstanceCreationExpression) {
    final typeName = _baseTypeName(candidate.constructorName.type.toSource());
    if (index.classes.containsKey(typeName)) return candidate;
  }
  final src = candidate.toSource();
  if (src.contains('toJson') || src.contains('toMap')) return candidate;
  if (candidate is SetOrMapLiteral) return candidate;
  return null;
}

Expression? _optionsHeaders(Expression? options, Analysis analysis) {
  if (options == null) return null;
  return analysis.calls.callAt(options)?.named('headers');
}

Map<String, String> _extractHeaderMap(Expression? expr, Analysis analysis) {
  final result = <String, String>{};
  if (expr is! SetOrMapLiteral) return result;
  for (final element in expr.elements) {
    if (element is MapLiteralEntry) {
      final rawKey = element.key.toSource();
      final key = _stripQuotes(rawKey);
      final val = element.value.toSource();
      final cleanVal = val.length > 60 ? '${val.substring(0, 59)}…' : val;
      result[key.replaceFirst('HttpHeaders.', '')] = _stripQuotes(cleanVal);
    }
  }
  return result;
}

Map<String, String> _extractQueryParams(
  String urlText,
  Call? siteCall,
  Call? sink,
  FormalParameterList? params,
  Expression? configured,
) {
  final result = <String, String>{};
  // 1. From URL query string `?a=1&b={x}`
  final qIdx = urlText.indexOf('?');
  if (qIdx >= 0 && qIdx + 1 < urlText.length) {
    final queryPart = urlText.substring(qIdx + 1).split('#').first;
    for (final pair in queryPart.split('&')) {
      if (pair.isEmpty) continue;
      final eq = pair.indexOf('=');
      if (eq > 0) {
        final k = pair.substring(0, eq).trim();
        final v = pair.substring(eq + 1).trim();
        if (k.isNotEmpty) result[k] = v.isEmpty ? 'string' : v;
      } else {
        result[pair.trim()] = 'string';
      }
    }
  }
  // 2. From queryParameters map literal on siteCall, sink, or Uri arg
  void readMap(Expression? expr) {
    if (expr is SetOrMapLiteral) {
      for (final el in expr.elements) {
        final entry = el is MapLiteralEntry
            ? el
            : (el is IfElement && el.thenElement is MapLiteralEntry
                  ? el.thenElement as MapLiteralEntry
                  : null);
        if (entry != null) {
          final k = _stripQuotes(entry.key.toSource());
          if (k.isNotEmpty) {
            result.putIfAbsent(k, () => _stripQuotes(entry.value.toSource()));
          }
        }
      }
    } else if (expr is ConditionalExpression) {
      readMap(expr.thenExpression);
      readMap(expr.elseExpression);
    }
  }

  readMap(configured);
  readMap(siteCall?.named('queryParameters'));
  readMap(sink?.named('queryParameters'));
  if (siteCall != null && siteCall.positional.isNotEmpty) {
    final firstArg = siteCall.positional.first;
    if (firstArg is InstanceCreationExpression) {
      for (final a in firstArg.argumentList.arguments) {
        if (a is NamedArgument && a.name.lexeme == 'queryParameters') {
          readMap(a.argumentExpression);
        }
      }
    }
  }
  // 3. From Retrofit/Chopper `@Query('name')` annotations
  for (final p in params?.parameters ?? const <FormalParameter>[]) {
    for (final meta in p.metadata) {
      if (meta.name.name == 'Query') {
        final arg = meta.arguments?.arguments.firstOrNull;
        final key = arg == null
            ? (p.name?.lexeme ?? '')
            : _stripQuotes(arg.toSource());
        if (key.isNotEmpty) {
          result.putIfAbsent(key, () => p.name?.lexeme ?? 'string');
        }
      }
    }
  }
  return result;
}

List<(String, String)> _extractMethodParams(FormalParameterList? params) {
  final out = <(String, String)>[];
  for (final p in params?.parameters ?? const <FormalParameter>[]) {
    final name = p.name?.lexeme;
    if (name == null || name.isEmpty) continue;
    final raw = p.toSource().replaceAll(_paramCleanPattern, '').trim();
    final eqIdx = raw.indexOf(' = ');
    final noDef = (eqIdx >= 0 ? raw.substring(0, eqIdx) : raw).trim();
    final m = _typeNameSplitPattern.firstMatch(noDef);
    final type = m != null ? m.group(1)!.trim() : 'dynamic';
    out.add((type, name));
  }
  return out;
}

String? _inferRequestType({
  required Expression? bodyExpr,
  required String bodySource,
  required String verb,
  required List<(String, String)> methodParams,
  required FormalParameterList? parameters,
  required SymbolIndex index,
}) {
  // 1. Retrofit @Body() parameter
  for (final p in parameters?.parameters ?? const <FormalParameter>[]) {
    if (p.metadata.any((m) => m.name.name == 'Body')) {
      final match = methodParams
          .where((mp) => mp.$2 == p.name?.lexeme)
          .firstOrNull;
      if (match != null) return match.$1;
    }
  }
  // 2. Direct constructor in body arg: `LoginPostData(...)`
  if (bodyExpr is InstanceCreationExpression) {
    final name = _baseTypeName(bodyExpr.constructorName.type.toSource());
    if (name.isNotEmpty && !_primitiveTypes.contains(name)) return name;
  }
  // 3. `x.toJson()` / `x.toBodyJson()` / `x.toMap()` or `fooToJson(x)`
  final receiverVar =
      _toJsonCallPattern.firstMatch(bodySource)?.group(1) ??
      _funcToJsonPattern.firstMatch(bodySource)?.group(1);
  if (receiverVar != null) {
    final match = methodParams.where((mp) => mp.$2 == receiverVar).firstOrNull;
    if (match != null) {
      final base = _baseTypeName(match.$1);
      if (!_primitiveTypes.contains(base)) return match.$1;
    }
  }
  // 4. Fallback for POST/PUT/PATCH: first non-primitive project class param
  if (verb == 'POST' || verb == 'PUT' || verb == 'PATCH') {
    for (final mp in methodParams) {
      final base = _baseTypeName(mp.$1);
      if (!_primitiveTypes.contains(base) && index.classes.containsKey(base)) {
        return mp.$1;
      }
    }
  }
  return null;
}

List<String> _extractBodyKeys(
  String bodySource,
  String? requestType,
  SymbolIndex index,
) {
  final literalKeys = <String>[
    for (final m in _bodyKey.allMatches(bodySource)) m.group(1)!,
  ];
  if (literalKeys.isNotEmpty) return literalKeys.toSet().toList();
  if (requestType == null) return const [];
  final cls = index.classes[_baseTypeName(requestType)];
  if (cls == null || cls.fields.isEmpty) return const [];
  return cls.fields.keys.take(24).toList();
}

String? _inferResponseType({
  required Call? siteCall,
  required String? returnType,
  required SymbolIndex index,
}) {
  // 1. Explicit `mapper:` or `fromJson:` named argument (e.g. User.fromServerJson)
  final mapperExpr = siteCall?.named('mapper') ?? siteCall?.named('fromJson');
  if (mapperExpr != null) {
    final m = _mapperRefPattern.firstMatch(mapperExpr.toSource());
    if (m != null) return m.group(1);
  }
  // 2. Unwrap generics from returnType
  final candidate = _unwrapModelType(returnType);
  if (candidate == null) return null;
  if (_primitiveTypes.contains(candidate)) return null;
  if (index.classes.containsKey(candidate) ||
      RegExp(r'^[A-Z]\w+$').hasMatch(candidate)) {
    return candidate;
  }
  return null;
}

String? _unwrapModelType(String? rawType) {
  if (rawType == null || rawType.isEmpty) return null;
  var t = rawType.trim();
  while (t.endsWith('?')) {
    t = t.substring(0, t.length - 1).trim();
  }
  final lt = t.indexOf('<');
  final gt = t.lastIndexOf('>');
  if (lt > 0 && gt > lt) {
    final outer = t.substring(0, lt).trim();
    final inner = t.substring(lt + 1, gt).trim();
    if (_wrapperGenerics.contains(outer)) {
      return _unwrapModelType(inner);
    }
    if (outer == 'Either' || outer == 'ResultDart' || outer == 'TaskEither') {
      final parts = _splitTopLevelComma(inner);
      if (parts.length == 2) return _unwrapModelType(parts[1]);
    }
  }
  final base = _baseTypeName(t);
  return base.isEmpty ? null : base;
}

List<String> _splitTopLevelComma(String s) {
  final parts = <String>[];
  var depth = 0, start = 0;
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c == 0x3c) {
      depth++;
    } else if (c == 0x3e && depth > 0) {
      depth--;
    } else if (c == 0x2c && depth == 0) {
      parts.add(s.substring(start, i).trim());
      start = i + 1;
    }
  }
  parts.add(s.substring(start).trim());
  return parts;
}

String _baseTypeName(String raw) {
  var t = raw.trim();
  while (t.endsWith('?')) {
    t = t.substring(0, t.length - 1).trim();
  }
  final lt = t.indexOf('<');
  if (lt > 0) t = t.substring(0, lt).trim();
  return t;
}

String _stripQuotes(String raw) {
  final t = raw.trim();
  if (t.length >= 2 &&
      ((t.startsWith("'") && t.endsWith("'")) ||
          (t.startsWith('"') && t.endsWith('"')))) {
    return t.substring(1, t.length - 1);
  }
  return t;
}
