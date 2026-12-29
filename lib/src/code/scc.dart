/// Iterative strongly connected components (Tarjan's algorithm).
library;

import 'dart:math' as math;

class _Frame {
  _Frame(this.node, this.neighbors);

  final String node;
  final List<String> neighbors;
  int nextIndex = 0;
}

/// Returns all strongly connected components of size > 1 in [graph],
/// sorted by component size descending.
///
/// Uses an explicit stack so arbitrarily deep graphs do not overflow the call
/// stack.
List<List<String>> findStronglyConnectedComponents(
  Map<String, Iterable<String>> graph,
) {
  final indexByNode = <String, int>{};
  final lowLink = <String, int>{};
  final sccStack = <String>[];
  final onStack = <String>{};
  final components = <List<String>>[];
  var nextIndex = 0;

  for (final start in graph.keys.toList()) {
    if (indexByNode.containsKey(start)) {
      continue;
    }
    final callStack = <_Frame>[
      _Frame(start, graph[start]?.toList() ?? const []),
    ];
    indexByNode[start] = lowLink[start] = nextIndex++;
    sccStack.add(start);
    onStack.add(start);

    while (callStack.isNotEmpty) {
      final frame = callStack.last;
      final node = frame.node;

      if (frame.nextIndex < frame.neighbors.length) {
        final neighbor = frame.neighbors[frame.nextIndex++];
        if (!indexByNode.containsKey(neighbor)) {
          indexByNode[neighbor] = lowLink[neighbor] = nextIndex++;
          sccStack.add(neighbor);
          onStack.add(neighbor);
          callStack.add(
            _Frame(neighbor, graph[neighbor]?.toList() ?? const []),
          );
        } else if (onStack.contains(neighbor)) {
          lowLink[node] = math.min(lowLink[node]!, indexByNode[neighbor]!);
        }
        continue;
      }

      callStack.removeLast();
      if (callStack.isNotEmpty) {
        final parent = callStack.last.node;
        lowLink[parent] = math.min(lowLink[parent]!, lowLink[node]!);
      }

      if (lowLink[node] == indexByNode[node]) {
        final component = <String>[];
        while (true) {
          final member = sccStack.removeLast();
          onStack.remove(member);
          component.add(member);
          if (member == node) {
            break;
          }
        }
        if (component.length > 1) {
          components.add(component);
        }
      }
    }
  }

  components.sort((a, b) => b.length.compareTo(a.length));
  return components;
}
