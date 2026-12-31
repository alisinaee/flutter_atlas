/// Typed container models holding the assembled project map before JSON
/// serialization.
library;

import 'hubs.dart';
import 'steps.dart';
import 'api_calls.dart';
import 'api_uses.dart';
import 'coverage.dart';
import 'findings.dart';
import 'models.dart';
import 'overlays.dart';
import 'packages.dart';
import 'project_adapters.dart';
import 'platforms.dart';
import 'reactions.dart';
import 'screens_nav.dart';
import 'state_holders.dart';
import 'storage.dart';
import 'translations.dart';
import 'wireframes.dart';

/// A message a screen shows.
typedef ScreenMessage = ({String? text, String file, int line});

/// Assembled per-screen summary ready for serialization.
class ScreenSummary {
  const ScreenSummary({
    required this.id,
    required this.route,
    required this.kind,
    required this.argumentType,
    required this.file,
    required this.line,
    required this.wireframe,
    required this.parts,
    required this.partCount,
    required this.logic,
    required this.apis,
    required this.keyCount,
    required this.sampleKeys,
    required this.hardcodedCount,
    required this.overlays,
    this.steps,
    this.messages = const [],
  });

  final ScreenSteps? steps;

  /// Snackbars and toasts this screen's own code words.
  final List<ScreenMessage> messages;

  final String id;
  final String route;
  final String kind;
  final String? argumentType;
  final String file;
  final int line;
  final List<WireframeItem> wireframe;
  final List<String> parts;
  final int partCount;
  final List<String> logic;
  final List<String> apis;
  final int keyCount;
  final List<String> sampleKeys;
  final int hardcodedCount;
  final List<WidgetOverlay> overlays;
}

/// Complete typed map model before serialization to JSON.
class ProjectMapData {
  const ProjectMapData({
    required this.name,
    required this.repo,
    required this.description,
    required this.commit,
    required this.date,
    required this.lines,
    required this.fileCount,
    required this.classCount,
    required this.widgetCount,
    required this.testCount,
    required this.screens,
    required this.edges,
    required this.unresolved,
    required this.overlayCount,
    required this.overlays,
    required this.logicHolders,
    required this.logicKindCounts,
    required this.providerKindCounts,
    required this.selectedTriggers,
    required this.totalTriggerCount,
    required this.reactions,
    required this.observerCount,
    required this.apiCalls,
    this.apiUses = const {},
    required this.storageOps,
    required this.models,
    required this.totalModelCount,
    required this.i18n,
    required this.hardcodedTexts,
    required this.platforms,
    required this.packages,
    required this.findings,
    required this.coverage,
    required this.externalNavs,
    required this.selfNavs,
    this.hubs = const [],
    this.adapterUsage = const [],
  });

  /// Matches per configured adapter; empty without adapters.
  final List<AdapterUsage> adapterUsage;

  final String name;
  final String repo;
  final String description;
  final String commit;
  final String date;
  final int lines;
  final int fileCount;
  final int classCount;
  final int widgetCount;
  final int testCount;
  final List<ScreenSummary> screens;
  final List<NavEdge> edges;
  final List<UnresolvedNav> unresolved;
  final int overlayCount;
  final List<OverlayCall> overlays;
  final List<LogicHolder> logicHolders;
  final Map<String, int> logicKindCounts;
  final Map<String, int> providerKindCounts;
  final List<UiTrigger> selectedTriggers;
  final int totalTriggerCount;
  final Map<String, List<StateUiReaction>> reactions;
  final int observerCount;
  final List<ApiCall> apiCalls;

  /// What starts each request, for those that something else calls.
  final Map<ApiCall, List<ApiUse>> apiUses;
  final List<StorageOp> storageOps;
  final List<DataModel> models;
  final int totalModelCount;
  final I18nSummary? i18n;
  final List<HardcodedText> hardcodedTexts;
  final PlatformAnalysis platforms;
  final List<PackageEntry> packages;
  final List<MapFinding> findings;
  final CoverageStats coverage;
  final List<ExternalNav> externalNavs;
  final List<SelfNav> selfNavs;
  final List<Hub> hubs;
}
