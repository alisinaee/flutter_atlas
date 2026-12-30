/// The small amount of knowledge about package types that the scanner needs,
/// taken from each package's public API.
library;

/// Direct supertypes of package classes that projects commonly extend.
const Map<String, List<String>> packageSupertypes = {
  // Flutter foundation.
  'ValueNotifier': ['ChangeNotifier'],
  'TextEditingController': ['ValueNotifier'],
  'TransformationController': ['ValueNotifier'],
  'ScrollController': ['ChangeNotifier'],
  'PageController': ['ScrollController'],
  'TabController': ['ChangeNotifier'],
  'FocusNode': ['ChangeNotifier'],
  'RestorableProperty': ['ChangeNotifier'],
  'RestorableListenable': ['RestorableProperty'],
  'RestorableChangeNotifier': ['RestorableListenable'],
  'RestorableValue': ['RestorableProperty'],
  'RestorableInt': ['RestorableValue'],
  'RestorableDouble': ['RestorableValue'],
  'RestorableBool': ['RestorableValue'],
  'RestorableString': ['RestorableValue'],
  'RestorableTextEditingController': ['RestorableChangeNotifier'],
  // bloc / hydrated_bloc / replay_bloc.
  'HydratedBloc': ['Bloc'],
  'HydratedCubit': ['Cubit'],
  'ReplayBloc': ['Bloc'],
  'ReplayCubit': ['Cubit'],
  // GetX.
  'SuperController': ['GetxController'],
  'FullLifeCycleController': ['GetxController'],
  // Routes and pages.
  'MaterialPageRoute': ['PageRoute'],
  'CupertinoPageRoute': ['PageRoute'],
  'PageRouteBuilder': ['PageRoute'],
  'PageRoute': ['Route'],
  'MaterialPage': ['Page'],
  'CupertinoPage': ['Page'],
  'CustomTransitionPage': ['Page'],
  'NoTransitionPage': ['CustomTransitionPage'],
  // package:http.
  'IOClient': ['Client'],
  'RetryClient': ['BaseClient'],
  'BaseClient': ['Client'],
  'DioForNative': ['Dio'],
};

/// Base classes whose subclasses are widgets.
const Set<String> widgetBases = {
  'StatelessWidget',
  'StatefulWidget',
  'ConsumerWidget',
  'ConsumerStatefulWidget',
  'HookWidget',
  'HookConsumerWidget',
  'StatefulHookWidget',
  'StatefulHookConsumerWidget',
  'GetView',
  'GetWidget',
  'StatelessElement',
};

/// Return types of package members, keyed by `Type.member`.
const Map<String, String> packageMemberTypes = {
  'SharedPreferences.getInstance': 'SharedPreferences',
  'SharedPreferencesWithCache.create': 'SharedPreferencesWithCache',
  'Hive.openBox': 'Box',
  'Hive.openLazyBox': 'LazyBox',
  'Hive.box': 'Box',
  'Hive.lazyBox': 'LazyBox',
  'DatabaseFactory.openDatabase': 'Database',
  'FirebaseFirestore.instance': 'FirebaseFirestore',
  'Isar.open': 'Isar',
  'Isar.openSync': 'Isar',
  'Isar.getInstance': 'Isar',
  'BuildContext.router': 'StackRouter',
  'GoRouter.of': 'GoRouter',
  'Routemaster.of': 'Routemaster',
  'AutoRouter.of': 'StackRouter',
  'Navigator.of': 'NavigatorState',
  'StoreRef.record': 'RecordRef',
  'StoreRef.query': 'QueryRef',
  'intMapStoreFactory.store': 'StoreRef',
  'stringMapStoreFactory.store': 'StoreRef',
};

/// Return types of top-level package functions and variables.
const Map<String, String> packageGlobalTypes = {
  'openDatabase': 'Database',
  'databaseFactory': 'DatabaseFactory',
  'databaseFactoryIo': 'DatabaseFactory',
  'databaseFactoryWeb': 'DatabaseFactory',
  'getTemporaryDirectory': 'Directory',
  'getApplicationDocumentsDirectory': 'Directory',
  'getApplicationSupportDirectory': 'Directory',
  'getExternalStorageDirectory': 'Directory',
  'getDownloadsDirectory': 'Directory',
  'getLibraryDirectory': 'Directory',
  'getApplicationCacheDirectory': 'Directory',
};
