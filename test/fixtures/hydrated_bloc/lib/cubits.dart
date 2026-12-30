import 'package:hydrated_bloc/hydrated_bloc.dart';

class CounterCubit extends HydratedCubit<int> {
  CounterCubit() : super(0);

  @override
  int? fromJson(Map<String, dynamic> json) => json['value'] as int;

  @override
  Map<String, dynamic>? toJson(int state) => {'value': state};
}

class ThemeCubit extends HydratedCubit<String> {
  ThemeCubit(this.name) : super('');

  final String name;

  @override
  String get id => name;

  @override
  String? fromJson(Map<String, dynamic> json) => null;

  @override
  Map<String, dynamic>? toJson(String state) => null;
}

abstract class SavedCubit extends HydratedCubit<int> {
  SavedCubit() : super(0);

  @override
  String get storagePrefix => 'saved';

  @override
  int? fromJson(Map<String, dynamic> json) => null;

  @override
  Map<String, dynamic>? toJson(int state) => null;
}

class SettingsCubit extends SavedCubit {}
