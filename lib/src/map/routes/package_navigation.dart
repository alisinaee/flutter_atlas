/// The navigation calls of Beamer, Routemaster and Qlevar. Each counts only in
/// a file that imports its package.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/analysis.dart';

/// A routing package's navigation call; [destination] is `null` when where it
/// goes cannot be read.
typedef PackageNavigation = ({Expression? destination});

const Set<String> _beamNamed = {
  'beamToNamed', 'beamToReplacementNamed', 'popToNamed', //
};
const Set<String> _beamLocations = {'beamTo', 'beamToReplacement'};
const Set<String> _routemasterVerbs = {'push', 'replace'};
const Set<String> _qlevarVerbs = {
  'to', 'toName', 'replaceAll', 'replaceAllWithName', 'replaceLast', //
  'replaceLastName', 'popUntilOrPush', 'popUntilOrPushName',
};

/// What [call] asks a routing package to show, or `null` when it is not such a
/// call.
PackageNavigation? packageNavigation(Analysis analysis, Call call) {
  final beam = _beamNamed.contains(call.name);
  final location = _beamLocations.contains(call.name);
  if ((beam || location) && call.unit.importsPackage('beamer')) {
    // The project's own method of this name is followed instead.
    if (analysis.calls.targets(call).isNotEmpty) return null;
    return (destination: beam ? call.at(0) : null);
  }
  final target = call.target;
  if (target == null) return null;
  if (_routemasterVerbs.contains(call.name) &&
      call.unit.importsPackage('routemaster') &&
      analysis.resolver.typeOf(target)?.name == 'Routemaster') {
    return (destination: _absolute(call.at(0)));
  }
  final written = target.toSource();
  if (_qlevarVerbs.contains(call.name) &&
      (written == 'QR' || written == 'QR.navigator') &&
      call.unit.importsPackage('qlevar_router')) {
    return (destination: call.at(0));
  }
  return null;
}

/// `push('details')` is relative to the page shown, which is not known.
Expression? _absolute(Expression? path) =>
    path is SimpleStringLiteral && !path.value.startsWith('/') ? null : path;
