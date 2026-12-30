/// GetX: `GetPage(name: ..., page: () => Screen())`.
library;

import 'route_table.dart';

/// Adds GetX named pages, wherever their list is declared.
void readGetX(RouteTable table) {
  for (final call in table.analysis.calls.constructionsOf('GetPage')) {
    final name = call.named('name');
    final page = call.named('page');
    if (name == null || page == null) continue;
    final path = table.analysis.evaluator.text(name).text;
    table.add(
      RouteEntry(
        screens: table.finder.find(page).screens,
        system: 'getx',
        at: call.node,
        path: path,
        name: path,
      ),
    );
  }
}
