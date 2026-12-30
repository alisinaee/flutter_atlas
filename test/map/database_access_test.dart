import 'package:test/test.dart';

import 'fixture_dir.dart';
import 'map_fixture.dart';

List<String> _accesses(Map<String, Object?> map) =>
    [for (final op in listOf(map, 'store')) '${at(op)} ${op['op']} ${op['k']}']
      ..sort();

void main() {
  test('lists every Isar access with its collection, and nothing else', () {
    const repo = 'note_repository.dart';
    expect(
      _accesses(mapOfFixture('isar')),
      [
        '$repo:13 put isar:notes',
        '$repo:15 get isar:notes',
        '$repo:17 where isar:notes',
        '$repo:22 delete isar:Note',
        '$repo:27 putAll isar:Tag',
      ]..sort(),
    );
  });

  test('lists every ObjectBox access with its entity, and nothing else', () {
    const repo = 'task_repository.dart';
    expect(
      _accesses(mapOfFixture('objectbox')),
      [
        '$repo:13 put objectbox:Task',
        '$repo:15 get objectbox:Task',
        '$repo:17 remove objectbox:Task',
        '$repo:19 query objectbox:Task',
        '$repo:23 putMany objectbox:Task',
      ]..sort(),
    );
  });

  test('lists the persisted state of hydrated classes under their token', () {
    const file = 'cubits.dart';
    expect(
      _accesses(mapOfFixture('hydrated_bloc')),
      [
        '$file:7 fromJson CounterCubit',
        '$file:10 toJson CounterCubit',
        '$file:22 fromJson ThemeCubit{name}',
        '$file:25 toJson ThemeCubit{name}',
        '$file:35 fromJson saved',
        '$file:38 toJson saved',
      ]..sort(),
    );
  });
}
