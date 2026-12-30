import 'package:analyzer/dart/analysis/results.dart';
import 'package:xml/xml.dart';

import '../atlas.dart';
import 'context.dart';
import 'deeplink_routes.dart';
import 'health.dart';
import 'library_files.dart';

/// Reports web link paths declared in the Android manifest that no route of the
/// app's declarative route table can show.
class DeeplinkRouteMismatchRule extends Rule {
  const DeeplinkRouteMismatchRule();

  @override
  String get id => 'deeplink-route-mismatch';

  @override
  String get summary =>
      'The Android manifest opens the app for a link path that no route matches.';

  static const String _manifest = 'android/app/src/main/AndroidManifest.xml';

  /// Packages that receive links themselves, or declare routes unread here.
  static const Set<String> _linkPackages = {
    'app_links',
    'uni_links',
    'uni_links3',
    'firebase_dynamic_links',
    'flutter_branch_sdk',
    'auto_route',
    'fluro',
    'get',
    'beamer',
    'routemaster',
    'qlevar_router',
    'flutter_modular',
  };

  @override
  Iterable<Finding> run(RuleContext context) sync* {
    final xml = context.readFile(_manifest);
    if (xml == null || _handlesLinksItself(context)) return;
    final links = _webLinks(xml);
    if (links.isEmpty) return;
    final Map<String, ParseStringResult>? files = context.parsedProject();
    if (files == null) return;
    final routes = readDeclaredRoutes(files);
    if (routes == null) return;

    for (final link in links) {
      if (routes.paths.any(link.canReach)) continue;
      yield Finding(
        rule: id,
        severity: Severity.risk,
        title:
            'Link ${link.attribute} "${link.value}" on ${link.host} matches no route',
        detail:
            'The Android manifest opens the app for ${link.attribute}="${link.value}" '
            'on ${link.host}, but none of the ${routes.paths.length} declared '
            'route paths can match such a link.',
        evidence: dedupeEvidence([
          Evidence(_manifest, _lineOf(xml, link)),
          routes.declaredAt,
        ]),
        fix:
            'Add a route for "${link.value}", or remove the path from the intent filter.',
      );
    }
  }

  bool _handlesLinksItself(RuleContext context) {
    final dependencies = asMap(context.pubspecYaml?['dependencies']);
    if (dependencies == null) return true;
    return dependencies.keys.any(_linkPackages.contains) ||
        context.ir.any(
          (file) => asStringList(
            file['imports'],
          ).any((i) => i.startsWith('package:app_links/')),
        );
  }

  int _lineOf(String xml, _Link link) {
    final needle = 'android:${link.attribute}="${link.value}"';
    final at = xml.indexOf(needle);
    return at < 0 ? 1 : '\n'.allMatches(xml.substring(0, at)).length + 1;
  }

  /// http(s) paths of the browsable intent filters of the Flutter activity.
  List<_Link> _webLinks(String source) {
    final XmlDocument document;
    try {
      document = XmlDocument.parse(source);
    } on XmlException {
      return const [];
    }
    final disabled = document
        .findAllElements('meta-data')
        .any(
          (e) =>
              e.getAttribute('android:name') == 'flutter_deeplinking_enabled' &&
              e.getAttribute('android:value') == 'false',
        );
    if (disabled) return const [];

    final links = <String, _Link>{};
    for (final activity in document.findAllElements('activity')) {
      final name = activity.getAttribute('android:name') ?? '';
      if (!name.endsWith('MainActivity')) continue;
      for (final filter in activity.findElements('intent-filter')) {
        for (final link in _filterLinks(filter)) {
          links['${link.attribute} ${link.value}'] ??= link;
        }
      }
    }
    return links.values.toList();
  }

  Iterable<_Link> _filterLinks(XmlElement filter) sync* {
    bool has(String element, String name) => filter
        .findElements(element)
        .any((e) => e.getAttribute('android:name') == name);
    if (!has('action', 'android.intent.action.VIEW') ||
        !has('category', 'android.intent.category.BROWSABLE')) {
      return;
    }
    final data = filter.findElements('data').toList();
    Iterable<String> values(String attribute) => [
      for (final e in data) ?e.getAttribute('android:$attribute'),
    ];
    final schemes = values('scheme').toSet();
    final host = values('host').firstOrNull;
    if (host == null || !schemes.any({'http', 'https'}.contains)) return;
    for (final attribute in const ['path', 'pathPrefix', 'pathPattern']) {
      for (final value in values(attribute)) {
        // Build placeholders and resources are not paths.
        if (value.startsWith('/') && !value.contains(r'$')) {
          yield _Link(host, attribute, value);
        }
      }
    }
  }
}

/// One path an intent filter accepts.
class _Link {
  const _Link(this.host, this.attribute, this.value);

  final String host;
  final String attribute;
  final String value;

  /// Whether some URL this entry accepts could be shown by [route]. Errs
  /// towards yes: a pattern is compared by its literal start only.
  bool canReach(String route) {
    var text = value;
    var exact = attribute == 'path';
    if (attribute == 'pathPattern') {
      final wildcard = value.indexOf(RegExp(r'[.*\\]'));
      if (wildcard < 0) {
        exact = true;
      } else {
        final repeats = value[wildcard] == '*';
        text = value.substring(0, repeats ? wildcard - 1 : wildcard);
      }
    }
    final wanted = _segments(text);
    final pattern = _segments(route);
    if (pattern.length < wanted.length) return false;
    if (exact && pattern.length != wanted.length) return false;
    for (var i = 0; i < wanted.length; i++) {
      if (pattern[i].startsWith(':')) continue;
      final partial = !exact && i == wanted.length - 1 && !text.endsWith('/');
      final matches = partial
          ? pattern[i].startsWith(wanted[i])
          : pattern[i] == wanted[i];
      if (!matches) return false;
    }
    return true;
  }

  static List<String> _segments(String path) =>
      path.split('/').where((s) => s.isNotEmpty).toList();
}
