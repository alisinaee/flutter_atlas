import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/ui_action_rules.dart';
import 'package:flutter_atlas/src/health/ui_context_await_rule.dart';
import 'package:flutter_atlas/src/health/ui_controller_rules.dart';
import 'package:flutter_atlas/src/health/ui_error_state_rule.dart';
import 'package:test/test.dart';

import 'fixture.dart';

List<Finding> _controllers(String members, {Map<String, String>? extra}) =>
    check(
      const ControllerNotDisposedRule(),
      project(
        files: {
          'lib/page.dart':
              'class _PageState extends State<Page> {\n$members\n}',
          ...?extra,
        },
      ),
    );

void main() {
  group('action-unimplemented', () {
    Map<String, Object?> trigger(String thrown) => {
      'w': 'DeleteButton',
      'f': 'lib/page.dart',
      'l': 5,
      'tr': {
        'c': 'Repo',
        'm': 'delete',
        'f': 'lib/repo.dart',
        'ch': [
          {'throw': thrown, 'l': 9},
        ],
      },
    };

    test('reports a throw reached from a button', () {
      final context = project(
        map: {
          'trig': [trigger('UnimplementedError()')],
        },
      );
      final finding = check(const ActionUnimplementedRule(), context).single;
      expect(places(finding), ['lib/page.dart:5', 'lib/repo.dart:9']);
    });

    test('ignores an ordinary error', () {
      final context = project(
        map: {
          'trig': [trigger('StateError("gone")')],
        },
      );
      expect(check(const ActionUnimplementedRule(), context), isEmpty);
    });
  });

  group('empty-handler', () {
    List<Finding> run(String body, {String main = 'final a = Page();'}) =>
        check(
          const EmptyHandlerRule(),
          project(
            files: {
              'lib/page.dart':
                  'class Page { build() => TextButton(onPressed: $body); }',
              'lib/main.dart': main,
            },
          ),
        );

    test('reports an empty closure', () {
      expect(run('() {}').single.severity, Severity.risk);
    });

    test('accepts an explained no-op', () {
      expect(run('() { /* the sheet closes itself */ }'), isEmpty);
    });

    test('ignores the callbacks of a controlled text field', () {
      final context = project(
        files: {
          'lib/page.dart':
              'class Page { build() => Search(controller: c, '
              'onSubmitted: (_) {}); d() => TextField(onChanged: (_) {}); }',
          'lib/main.dart': 'final a = Page();',
        },
      );
      expect(check(const EmptyHandlerRule(), context), isEmpty);
    });

    test('ignores a widget that nothing builds', () {
      expect(run('() {}', main: 'void main() {}'), isEmpty);
    });
  });

  group('controller-not-disposed', () {
    const field = 'final _c = TextEditingController();';

    test('reports a controller that is never disposed', () {
      final finding = _controllers(field).single;
      expect(finding.severity, Severity.risk);
      expect(places(finding), ['lib/page.dart:2']);
    });

    test('accepts disposal through a helper and a loop', () {
      expect(
        _controllers('''
$field
final _d = FocusNode();
void dispose() { _release(); super.dispose(); }
void _release() { for (final x in [_c, _d]) { x.dispose(); } }
'''),
        isEmpty,
      );
    });

    test('accepts a tear-off handed to someone else', () {
      expect(
        _controllers('$field\nvoid initState() { onDispose(_c.dispose); }'),
        isEmpty,
      );
    });

    test('accepts a controller supplied by the parent', () {
      expect(
        _controllers(
          'late final ScrollController _c;\n'
          'void initState() { _c = widget.controller; }',
        ),
        isEmpty,
      );
    });

    test('mentions the fallback when the parent may supply one', () {
      final finding = _controllers(
        'late final FocusNode _f;\n'
        'void initState() { _f = widget.node ?? FocusNode(); }',
      ).single;
      expect(finding.detail, contains('fallback'));
    });

    test('accepts a mixin that names the field', () {
      final findings = check(
        const ControllerNotDisposedRule(),
        project(
          files: {
            'lib/page.dart':
                'class _PageState extends State<Page> with Closer {\n'
                '  final input = TextEditingController();\n}',
            'lib/closer.dart': 'mixin Closer { void shut() => input; }',
          },
          ir: [
            {
              'f': 'lib/closer.dart',
              'classes': [
                {'n': 'Closer'},
              ],
            },
          ],
        ),
      );
      expect(findings, isEmpty);
    });

    test('stays silent for a notifier nobody listens to', () {
      expect(_controllers('final _n = ValueNotifier(0);'), isEmpty);
    });

    test('only notes a notifier the State listens to', () {
      final finding = _controllers(
        'late final _n = ValueNotifier(0)..addListener(_update);',
      ).single;
      expect(finding.severity, Severity.note);
      expect(finding.detail, contains('not necessarily a leak'));
    });
  });

  group('context-after-await', () {
    List<Finding> run(String guard) => check(
      const ContextAfterAwaitRule(),
      project(
        files: {
          'lib/page.dart':
              '''
class _PageState extends State<Page> {
  Future<void> save() async {
    await store();
    $guard
    Navigator.of(context).pop();
  }
}''',
        },
      ),
    );

    test('reports a use after the gap', () {
      expect(places(run('').single), ['lib/page.dart:3', 'lib/page.dart:5']);
    });

    test('accepts an isClosed check', () {
      expect(run('if (isClosed) return;'), isEmpty);
    });

    test('accepts the builder context of a route', () {
      final context = project(
        files: {
          'lib/page.dart': '''
Future<void> ask(BuildContext context) async {
  await showDialog(
    context: context,
    builder: (context) => TextButton(onPressed: () => Navigator.pop(context)),
  );
}''',
        },
      );
      expect(check(const ContextAfterAwaitRule(), context), isEmpty);
    });

    test('accepts a mounted check', () {
      expect(run('if (!mounted) return;'), isEmpty);
    });
  });

  group('error-state-not-shown', () {
    List<Finding> run(String builder) => check(
      const ErrorStateNotShownRule(),
      project(
        files: {
          'lib/cart_cubit.dart': 'class CartCubit { f() => CartError(); }',
          'lib/cart_state.dart': 'class CartError extends CartState {}',
          'lib/page.dart':
              'build() => BlocBuilder<CartCubit, CartState>'
              '(builder: (context, state) => $builder);',
        },
        ir: [
          irMethod('lib/page.dart', [
            {'n': 'BlocBuilder', 'ta': '<CartCubit, CartState>', 'l': 1},
          ]),
        ],
        map: {
          'logic': [
            {
              'n': 'CartCubit',
              'k': 'Cubit',
              'f': 'lib/cart_cubit.dart',
              'l': 1,
              'x': 'Cubit<CartState>',
              'states': ['CartError'],
            },
          ],
        },
      ),
    );

    test('reports an error state no widget names', () {
      expect(run('Text("cart")'), hasLength(1));
    });

    test('accepts a pattern naming the state', () {
      expect(
        run('switch (state) { CartError() => Text("x"), _ => Text("y") }'),
        isEmpty,
      );
    });

    test('stays silent when a catch-all shows an error', () {
      expect(run('state is CartLoaded ? List() : ErrorView()'), isEmpty);
    });
  });
}
