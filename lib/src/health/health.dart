import '../atlas.dart';
import 'code_rules.dart';
import 'context.dart';
import 'di_rules.dart';
import 'navigation_rules.dart';
import 'platform_rules.dart';
import 'provider_rules.dart';
import 'resource_rules.dart';
import 'security_rules.dart';
import 'ui_action_rules.dart';
import 'ui_context_await_rule.dart';
import 'ui_controller_rules.dart';
import 'ui_error_state_rule.dart';

export 'context.dart' show RuleContext;

/// Base contract for a whole-project health rule.
abstract class Rule {
  const Rule();

  /// Stable kebab-case rule identifier, e.g. `route-missing-argument`.
  String get id;

  /// One-line description of what this rule detects.
  String get summary;

  /// Evaluates this rule against [context] and returns zero or more findings.
  Iterable<Finding> run(RuleContext context);
}

/// All built-in whole-project health rules in deterministic order.
const List<Rule> defaultRules = [
  // Navigation
  RouteMissingArgumentRule(),
  RouteArgumentTypeRule(),
  RouteNotRegisteredRule(),
  ScreenWithoutEntryRule(),
  // UI and widget lifecycle
  ActionUnimplementedRule(),
  EmptyHandlerRule(),
  ErrorStateNotShownRule(),
  ControllerNotDisposedRule(),
  ContextAfterAwaitRule(),
  // Dependency injection
  ProviderMissingRule(),
  ServiceNotRegisteredRule(),
  // Platform & manifests
  AndroidPermissionMissingInReleaseRule(),
  IosUsageDescriptionMissingRule(),
  MacosNetworkEntitlementMissingRule(),
  PluginUnsupportedPlatformRule(),
  // Resources
  TranslationsIncompleteRule(),
  AssetNotDeclaredRule(),
  AssetMissingOnDiskRule(),
  // Storage, security & network
  StorageKeyReadNeverWrittenRule(),
  TokenStoredUnencryptedRule(),
  SensitiveDataLoggedRule(),
  CleartextHttpUrlRule(),
  LocalServerUrlRule(),
  // Code structure & quality
  ImportLoopRule(),
  LayerDirectionRule(),
  ComplexAndOftenChangedRule(),
  HotspotWithoutTestRule(),
  NoTestsRule(),
  UnusedPackageRule(),
];

/// Runs all enabled [rules] (defaulting to [defaultRules]) against [context].
///
/// Any rule whose [Rule.id] is in [disabled] is skipped. If a rule throws,
/// execution continues and the failure is recorded as a `note` finding with
/// rule `internal-error` pointing at `pubspec.yaml:1`.
List<Finding> runRules(
  RuleContext context, {
  Set<String> disabled = const {},
  Iterable<Rule>? rules,
}) {
  final activeRules = rules ?? defaultRules;
  final findings = <Finding>[];

  for (final rule in activeRules) {
    if (disabled.contains(rule.id)) continue;
    try {
      for (final finding in rule.run(context)) {
        if (finding.evidence.isEmpty) continue;
        findings.add(finding);
      }
    } catch (error) {
      findings.add(
        Finding(
          rule: 'internal-error',
          severity: Severity.note,
          title: 'Rule ${rule.id} failed while analyzing the project',
          detail: 'Running ${rule.id} raised an unexpected error: $error',
          evidence: const [Evidence('pubspec.yaml', 1)],
          fix:
              'Report this error with the scanned project details so the rule can handle this pattern safely.',
        ),
      );
    }
  }

  findings.sort(_compareFindings);
  return findings;
}

int _compareFindings(Finding a, Finding b) {
  final sev = a.severity.index.compareTo(b.severity.index);
  if (sev != 0) return sev;
  final rule = a.rule.compareTo(b.rule);
  if (rule != 0) return rule;
  final evA = a.evidence.first;
  final evB = b.evidence.first;
  final file = evA.file.compareTo(evB.file);
  if (file != 0) return file;
  final line = evA.line.compareTo(evB.line);
  if (line != 0) return line;
  return a.title.compareTo(b.title);
}
