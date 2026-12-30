/// State that `hydrated_bloc` keeps on the device: a write through `toJson`
/// and a read through `fromJson`, under the class's storage token.
library;

import '../types/analysis.dart';

/// One persisted read or write, at the method that converts the state.
class HydratedAccess {
  const HydratedAccess(this.method, this.operation, this.token);

  /// The `toJson` or `fromJson` declaration.
  final FunctionInfo method;

  /// `toJson` or `fromJson`.
  final String operation;

  /// `storagePrefix` and `id`, by default the class name.
  final String token;
}

const _hydratedBases = {'HydratedBloc', 'HydratedCubit', 'HydratedMixin'};

/// The persisted state of every concrete hydrated class.
Iterable<HydratedAccess> hydratedAccesses(Analysis analysis) sync* {
  final project = analysis.project;
  for (final cls in project.allClasses) {
    if (cls.isAbstract || !_isHydrated(project, cls)) continue;
    final token = _token(analysis, cls);
    for (final operation in const ['toJson', 'fromJson']) {
      final method = project.method(cls.name, operation);
      if (method != null && !method.isAbstract) {
        yield HydratedAccess(method, operation, token);
      }
    }
  }
}

/// Whether [cls] gets a hydrated base from the package, itself or through a
/// project class.
bool _isHydrated(Project project, ClassInfo cls) {
  final supers = project.supertypes(cls.name);
  final base = _hydratedBases.where(supers.contains).firstOrNull;
  if (base == null) return false;
  return supers.any((name) {
    final own = project.classNamed(name);
    return own != null &&
        project.fromPackage(base, own.unit, const ['hydrated_bloc']);
  });
}

/// The key the state is stored under, following overrides.
String _token(Analysis analysis, ClassInfo cls) {
  String? overridden(String getter) {
    final found = analysis.project.method(cls.name, getter);
    if (found == null || !found.isGetter) return null;
    final value = returnedExpressions(found.body).firstOrNull;
    return value == null ? '{$getter}' : analysis.evaluator.text(value).text;
  }

  return overridden('storageToken') ??
      '${overridden('storagePrefix') ?? cls.name}${overridden('id') ?? ''}';
}
