# Whole-project health rules

> **More Flutter & Dart packages:** [alisinaee.github.io/packages](https://alisinaee.github.io/packages/) · [flutter_atlas README](../README.md) · [Live Demo](https://alisinaee.github.io/flutter_atlas/)

`flutter_atlas` runs whole-project rules over the scanned IR, map, code graph, and project files. Every rule prioritizes precision: it reports a finding only when every link of the evidence is resolved, and stays silent when static analysis cannot be certain.

## Disabling rules

Turn off any rule in `flutter_atlas.yaml` at the project root:

```yaml
rules:
  layer-direction: off
  empty-handler: off
```

Callers pass the disabled rule ids to `runRules(context, disabled: disabledIds)`. If a rule throws unexpectedly, it does not stop the remaining rules; instead, `runRules` records a `note` finding with rule `internal-error` at `pubspec.yaml:1`.

## Rules

| Rule id | Severity | What it means | When it stays silent | How to turn it off |
|---|---|---|---|---|
| `route-missing-argument` | `bug` | A named route casts its argument to a non-nullable type, but a caller navigates to it without passing `arguments`. | When the route has no argument cast, accepts a nullable type (`T?`), or the caller passes an argument. | `rules: {route-missing-argument: off}` |
| `route-argument-type` | `bug` | A navigation call passes an argument whose statically resolved type is unrelated to the type cast by the target route. | When the argument type cannot be resolved statically, either type is `Object`/`dynamic`, or one type is a subtype of the other. | `rules: {route-argument-type: off}` |
| `route-not-registered` | `risk` | A `Navigator.*Named` call navigates to a resolved literal route name that is not registered in the app's route table. | When the route expression is dynamic/interpolated, is `'/'`, no route table is found, or `onGenerateRoute` parses routes dynamically (`startsWith`, `RegExp`, `Uri.parse`). | `rules: {route-not-registered: off}` |
| `screen-without-entry` | `note` | A registered screen has no known incoming navigation edge or external entry. | When any unresolved navigation exists (`map.unres` is non-empty), the screen is an entry route (`/`, `/home`, `/splash`, `/intro`), or it is embedded directly in `MaterialApp`/`PageView`/`IndexedStack`/`TabBarView`. | `rules: {screen-without-entry: off}` |
| `deeplink-route-mismatch` | `risk` | An `http`/`https` intent filter of `MainActivity` accepts a `path`, `pathPrefix` or `pathPattern` that no route of the `GoRouter` tree or app `routes:` map can match. | When the app handles links itself (`app_links`, `uni_links`, `onGenerateRoute` and similar) or uses another router; `flutter_deeplinking_enabled` is `false`; the router has a top-level `redirect`, `onException`, or an error page that reads the link; or any route is not written out in full. A pattern is compared by its literal start only. | `rules: {deeplink-route-mismatch: off}` |
| `action-unimplemented` | `bug` | A user action (traced UI trigger or interactive callback) reaches `throw UnimplementedError` or a `TODO` throw. | When unimplemented stubs are not reachable from any UI action. | `rules: {action-unimplemented: off}` |
| `empty-handler` | `risk` | An interactive callback (`onPressed`, `onTap`, `onLongPress`, `onDoubleTap`, `onChanged`, `onSubmitted`, `onClick`) is an empty closure. | When the callback is `null`, has a non-TODO comment inside, is a cancel/close/dismiss action, is `GestureDetector`/`InkWell`/private-widget `onTap`, or sits in a widget that nothing builds. `onChanged`/`onSubmitted` of a text field or a control with its own `controller` are ignored. | `rules: {empty-handler: off}` |
| `error-state-not-shown` | `risk` | A UI-observed `Bloc` or `Cubit` has an error/failure state class that no code names. | When no widget observes the holder; the state (or an error superclass) is checked or named outside the state and holder classes; a Bloc widget for the holder mentions an error or failure (a catch-all branch may show it); or a `.when`/`.map` handles errors. | `rules: {error-state-not-shown: off}` |
| `bloc-event-unhandled` | `bug` / `note` | A `Bloc` event that is added somewhere (`bug`), or belongs to the bloc's sealed event class (`note`), has no `on<>` handler for it or a supertype in the bloc or its parent classes. | When the bloc extends an unknown class or has a mixin, registers handlers through a generic method, a helper or `this`, overrides `add` or `mapEventToState`, or registers nothing; when the event name is ambiguous or used as a type argument elsewhere; or another bloc accepting the event handles it. | `rules: {bloc-event-unhandled: off}` |
| `controller-not-disposed` | `risk` / `note` | A `State` constructs a Flutter controller, `FocusNode` or `StreamController` and never calls `dispose()`/`close()` (`risk`). A `ValueNotifier` is reported only as a `note`, and only when the State adds a listener to it; this is not claimed to be a leak. | When the source is unavailable; the object comes from the parent; it is disposed anywhere in the State, handed on inside `dispose()` or its helpers, torn off (`_c.dispose`), registered with a helper or collection, or named by a project mixin of the State; a notifier has no listener added by the State. | `rules: {controller-not-disposed: off}` |
| `stream-subscription-not-cancelled` | `risk` | A `StreamSubscription` field of a `State`, `ChangeNotifier`, `Bloc`, `Cubit`, controller or class with `dispose()`/`close()` is filled by `.listen(` and never cancelled. | When it is cancelled anywhere in its library, handed to other code, or named by a project mixin; a public field that other files access; a list of subscriptions; a stream that ends by itself (`take`, `first`, `asStream`) or comes from a controller the class closes. | `rules: {stream-subscription-not-cancelled: off}` |
| `context-after-await` | `risk` | An `async` method or callback uses `BuildContext` after an `await` without an intervening `mounted` or `context.mounted` check. | When `mounted` or `context.mounted` guards the use (`if (!mounted) return;`, `if (mounted) { ... }`, `mounted ? ... : ...`), when the source file is unavailable for AST analysis, or when `context` is shadowed by a nested builder parameter. An `isClosed` guard counts too. | `rules: {context-after-await: off}` |
| `riverpod-ref-after-dispose` | `risk` / `note` | `ref` is used after an `await` without a `mounted` check in a `ConsumerState` (`risk`), or without `ref.mounted` in an auto-dispose notifier (`note`). | Behind a `mounted`/`ref.mounted` check or a check of a field set on disposal; for lines `context-after-await` already reports; for notifiers that are kept alive (including `ref.keepAlive()`), and for `build` and the methods it calls; for the `ref` of a nested `Consumer`; when `ref` is only passed on. | `rules: {riverpod-ref-after-dispose: off}` |
| `provider-missing` | `risk` | A widget reads a project-defined type via `Provider`/`BlocProvider`/`BlocBuilder` from `BuildContext`, and no provider supplies that type anywhere in the app. | When any provider creation in the app has a type that cannot be read (a value or `create` of unknown type, a generic type parameter, a `providers:` list built elsewhere, a provider subclass), any source file is unreadable, the lookup asks for `T?` or sits in `try`/`catch`, `bloc:` is passed, or the type is not declared in the project. | `rules: {provider-missing: off}` |
| `service-not-registered` | `risk` | Code resolves a type from `get_it`, and no `register*` call registers it. | When `get_it` is not used; no registration is visible; **any** registration has a type that cannot be read; `injectable` is used; the lookup is in a member nothing calls, asks for a type parameter, or is guarded with `isRegistered<T>()`. | `rules: {service-not-registered: off}` |
| `android-permission-missing-in-release` | `risk` | An Android permission is declared in debug or profile `AndroidManifest.xml` but absent from `android/app/src/main/AndroidManifest.xml`. | When Android is not enabled; for `INTERNET` when the app makes no API calls; for debug-only test harness permissions (`DISABLE_KEYGUARD`, `WAKE_LOCK`, `SYSTEM_ALERT_WINDOW`); or debug-only storage permissions without a storage/media plugin. Also silent when a locally available dependency declares the permission in its own manifest. | `rules: {android-permission-missing-in-release: off}` |
| `ios-usage-description-missing` | `risk` | An iOS app imports a known camera, photo library, location, microphone, or contacts plugin without the required non-empty `NS*UsageDescription` key in `ios/Runner/Info.plist`. | When iOS is not enabled, `Info.plist` is unavailable, the plugin is unused in `lib/`, or a conditional plugin (`image_picker`, `google_maps_flutter`) does not invoke the gated capability. | `rules: {ios-usage-description-missing: off}` |
| `macos-network-entitlement-missing` | `risk` / `note` | A sandboxed macOS app makes API calls without `com.apple.security.network.client` set to `true` in its entitlements. | When macOS is not enabled, App Sandbox is disabled, or the app makes no API calls. It is only a `note` while the macOS runner has template entitlements and no usage descriptions. | `rules: {macos-network-entitlement-missing: off}` |
| `plugin-unsupported-platform` | `risk` | An imported plugin's locally cached `pubspec.yaml` declares supported platforms that exclude one or more platforms enabled by the project, and usage is unguarded. | When the package's `pubspec.yaml` is not found locally in the pub cache, declares no platform list (pure Dart), or every importing file guards execution with a platform check or conditional import. | `rules: {plugin-unsupported-platform: off}` |
| `translations-incomplete` | `note` | One or more ARB translation locales contain fewer than 90% of the base language's keys (or `min_translation_coverage` percent; then it is a `bug`). | When the project has no i18n data or every locale covers at least 90% (or `min_translation_coverage`) of keys. | `rules: {translations-incomplete: off}` |
| `asset-not-declared` | `bug` | Code loads a literal asset path that is not covered by an entry or direct parent folder under `flutter: assets:` in `pubspec.yaml`. | When `pubspec.yaml` is unavailable, the path is dynamic/interpolated, starts with `packages/`, or passes a `package:` argument. Font files under `fonts:` and deferred-component assets count as declared; a load inside `try`/`catch` or with an error handler is not reported. | `rules: {asset-not-declared: off}` |
| `asset-missing-on-disk` | `risk` | An asset declared in `pubspec.yaml` (assets or fonts) or loaded by literal path in code does not exist on disk. | When the project root is unavailable, the path is dynamic/interpolated, belongs to another package (`packages/`), or exists in a resolution-aware subdirectory (`2.0x/`, `3.0x/`). Also silent for git-ignored paths and for loads that handle their failure. | `rules: {asset-missing-on-disk: off}` |
| `storage-key-read-never-written` | `risk` | A resolved literal or constant device storage key is read but never written anywhere in the project. | When the key is dynamic/unresolved, `(all)`, or written through any storage op or write helper. Also silent when the sources mention the key, or a constant holding it, anywhere other than in a read or delete. | `rules: {storage-key-read-never-written: off}` |
| `token-stored-unencrypted` | `risk` | A credential or token key is written as a string to unencrypted `SharedPreferences` or `GetStorage`. | When written to secure/encrypted storage, written as a non-string flag/timestamp (`setBool`, `setInt`), or the key is safe metadata (`expiry`, `has_`, `fcm`, `push`). | `rules: {token-stored-unencrypted: off}` |
| `hardcoded-secret-key` | `risk` | A string holds a live Stripe secret key, AWS access key id, GitHub or Slack token, Slack webhook URL or a private key with its body. Only the first four characters are shown. | For public keys (Firebase/Google `AIza…`, publishable and test keys), obvious placeholders, a private key header without a key, and comments. | `rules: {hardcoded-secret-key: off}` |
| `sensitive-data-logged` | `risk` | A logging call outputs an evaluated variable or expression with a sensitive name (password, token, secret, authorization header, etc.). | For plain static prose messages without interpolation, boolean/null/length checks (`token != null`, `token.length`), safe metadata names, or calls inside `assert()` / `if (kDebugMode)`. | `rules: {sensitive-data-logged: off}` |
| `cleartext-http-url` | `risk` | A hardcoded `http://` URL points to a remote host instead of using HTTPS. | For local/private hosts (handled by `local-server-url`), bare `'http://'` prefix checks (`startsWith`, `replaceFirst`, `RegExp`), and standard XML/schema namespace URLs (`w3.org`, `schemas.android.com`, etc.). | `rules: {cleartext-http-url: off}` |
| `local-server-url` | `risk` | A hardcoded URL points to `localhost`, `127.0.0.1`, `0.0.0.0`, `[::1]`, or a private LAN IP (`10.*`, `192.168.*`, `172.16-31.*`). | For string matching/replacement calls (`startsWith`, `contains`, `RegExp`) or code guarded inside `if (kDebugMode)`. | `rules: {local-server-url: off}` |
| `import-loop` | `note` up to 20 files, `risk` above | Files import each other in a cycle. With `max_import_cycles`, more loops than that is a `bug`; up to the limit nothing changes. Without a broken limit the severity depends only on the size of the largest cycle: more than 20 files is `risk`, 20 or fewer is `note`, in every project. | When no circular import groups exist. | `rules: {import-loop: off}` |
| `layer-direction` | `note` | One or more imports point from a lower inferred layer (`domain`, `data`, `logic`) to a higher layer (`interface`, `data`). | When no upward layer imports exist. | `rules: {layer-direction: off}` |
| `complex-and-often-changed` | `risk` | One or more files have both high branching complexity (`>= 60` decision points) and frequent changes (`>= 8` commits in the last year). | When no file meets both thresholds or git history has too few changes. | `rules: {complex-and-often-changed: off}` |
| `hotspot-without-test` | `risk` | Complex, frequently changed files are not directly imported by any test. | When the project has no tests (`no-tests` covers that), there are no hotspots, or every hotspot is imported by a test. | `rules: {hotspot-without-test: off}` |
| `no-tests` | `risk` | No `*_test.dart` files exist in the project. | When at least one test file exists, or when neither `map.ntest` nor a project directory is provided. | `rules: {no-tests: off}` |
| `unused-package` | `note` | A non-dev dependency is never imported or exported under `lib/`. | For SDK, icon, splash and lint packages, native-library packages (`*_libs*`), packages named in any Dart file under `lib/` (including generated and conditional imports) or referenced as `packages/<name>/` in `pubspec.yaml`. Platform implementations (`<plugin>_android` and similar) of a declared dependency are ignored. | `rules: {unused-package: off}` |
| `denied-import` | `bug` (an entry may lower it) | A file imports or exports a project file, or a package (`package:<name>`), that a `deny_imports` entry forbids; one finding per entry and importing file, at the directive line. | Without `deny_imports`, or when no directive matches `from` and `to`. `part` directives are not imports. | `rules: {denied-import: off}` |
| `internal-error` | `note` | A health rule threw an unexpected exception; the remaining rules still completed. | Whenever all rules run without throwing. | Cannot be disabled; fix or disable the failing rule id shown in the finding. |

## Limits

```yaml
deny_imports:
  - from: domain        # a layer, `area:<name>`, `package:<name>`, or a path pattern (with / or *)
    to: data
    reason: Domain must not depend on data.
    severity: risk      # optional; the default is bug
max_import_cycles: 0
min_translation_coverage: 95
```

A broken limit is a `bug`, so `check` fails on it with default flags. A `from`
or `to` that names no layer and no area of the project is reported by
`flutter_atlas validate` and `check`.

`package:<name>` in `to` means any import of that package, a workspace member or
an ordinary dependency; in `from` it means the files of the scanned package
itself. A name that is not the package's own, a workspace member or in
`dependencies`/`dev_dependencies` is reported the same way.

## Baseline and suppression

A **baseline** (`check --write-baseline`) means "known, fix later": the finding
is real, and only new places fail the check.

A **suppression** (`suppressions` in `flutter_atlas/overrides.json`) means
"wrong, and here is why". Each needs an `id` from `check --json --fail-on note` and a `reason`.
`check` leaves suppressed findings out and prints how many, never records them in
a baseline, and the report lists them in a closed "Suppressed" group.
