import 'package:flutter_atlas/src/map/json_names.dart';
import 'package:test/test.dart';

import 'map_fixture.dart';

/// `{dartName: jsonName}` of the model [name], or empty.
Map<Object?, Object?> namesOf(Map<String, String> files, String name) {
  final map = mapOfProject({'pubspec.yaml': 'name: demo\n', ...files});
  final model = listOf(map, 'models').firstWhere((m) => m['n'] == name);
  return {
    for (final pair in model['jn'] as List? ?? []) (pair as List)[0]: pair[1],
  };
}

String buildYaml(String builder, String rename) =>
    '''
targets:
  \$default:
    builders:
      $builder:
        options:
          field_rename: $rename
''';

const String userClass = r'''
@JsonSerializable()
class User {
  User(this.userId, this.title);
  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
  final String userId;
  final String title;
}
''';

void main() {
  test('renames like json_serializable', () {
    const expected = {
      FieldRename.none: ['userID', 'address2Line', 'URL'],
      FieldRename.snake: ['user_i_d', 'address2_line', 'u_r_l'],
      FieldRename.kebab: ['user-i-d', 'address2-line', 'u-r-l'],
      FieldRename.pascal: ['UserID', 'Address2Line', 'URL'],
      FieldRename.screamingSnake: ['USER_I_D', 'ADDRESS2_LINE', 'U_R_L'],
    };
    for (final MapEntry(key: rename, value: names) in expected.entries) {
      expect(
        [
          for (final n in ['userID', 'address2Line', 'URL']) rename.apply(n),
        ],
        names,
        reason: rename.name,
      );
    }
    expect(FieldRename.snake.apply('FirstBig'), 'first_big');
    expect(FieldRename.parse('.kebab'), FieldRename.kebab);
    expect(FieldRename.parse('nonsense'), isNull);
  });

  test('@JsonKey names and exclusions, only where they differ', () {
    final names = namesOf({
      'lib/a.dart': r'''
const key = 'from_const';

@JsonSerializable()
class Item {
  @JsonKey(name: 'item_id')
  final String id;
  @JsonKey(name: key)
  final String viaConst;
  @JsonKey(name: makeName())
  final String unreadable;
  @JsonKey(includeFromJson: false, includeToJson: false)
  final String cache;
  @JsonKey(ignore: true)
  final String old;
  @JsonKey(includeToJson: false)
  final String readOnly;
  @JsonKey(name: 'same')
  final String same;
  static const String tableName = 'items';
  factory Item.fromJson(Map<String, dynamic> json) => _$ItemFromJson(json);
}
''',
    }, 'Item');
    expect(names, {
      'id': 'item_id',
      'viaConst': 'from_const',
      'unreadable': null,
      'cache': false,
      'old': false,
    });
  });

  test('fieldRename on the class beats build.yaml', () {
    final files = {
      'build.yaml': buildYaml('json_serializable', 'snake'),
      'lib/a.dart':
          '''
$userClass
@JsonSerializable(fieldRename: FieldRename.kebab)
class Order {
  final String orderId;
  factory Order.fromJson(Map<String, dynamic> json) => _\$OrderFromJson(json);
}

@JsonSerializable(fieldRename: FieldRename.none)
class Raw {
  final String rawId;
  factory Raw.fromJson(Map<String, dynamic> json) => _\$RawFromJson(json);
}
''',
    };
    expect(namesOf(files, 'User'), {'userId': 'user_id'});
    expect(namesOf(files, 'Order'), {'orderId': 'order-id'});
    expect(namesOf(files, 'Raw'), isEmpty);
  });

  test('build.yaml is read under the long builder name too', () {
    expect(
      namesOf({
        'build.yaml': buildYaml(
          'json_serializable|json_serializable',
          'pascal',
        ),
        'lib/a.dart': userClass,
      }, 'User'),
      {'userId': 'UserId', 'title': 'Title'},
    );
  });

  test('a broken or oversized build.yaml means no renaming', () {
    for (final yaml in [
      'targets: [',
      'targets: 3',
      '${buildYaml('json_serializable', 'snake')}# ${'x' * 300000}\n',
    ]) {
      expect(
        namesOf({'build.yaml': yaml, 'lib/a.dart': userClass}, 'User'),
        isEmpty,
      );
    }
  });

  test('hand-written JSON code keeps its own names', () {
    expect(
      namesOf({
        'build.yaml': buildYaml('json_serializable', 'snake'),
        'lib/a.dart': '''
class Plain {
  Plain(this.userId);
  factory Plain.fromJson(Map<String, dynamic> j) => Plain(j['userId']);
  final String userId;
}
''',
      }, 'Plain'),
      isEmpty,
    );
  });

  test('freezed factory parameters', () {
    final files = {
      'build.yaml': buildYaml('json_serializable', 'snake'),
      'lib/a.dart': r'''
@freezed
sealed class Player with _$Player {
  const factory Player({
    @JsonKey(name: 'uid') required String userId,
    required int bestRating,
    @Default(0) @JsonKey(includeFromJson: false, includeToJson: false) int seen,
  }) = _Player;

  factory Player.fromJson(Map<String, dynamic> json) => _$PlayerFromJson(json);
}

@freezed
sealed class Team with _$Team {
  @JsonSerializable(fieldRename: FieldRename.pascal)
  const factory Team({required String teamName}) = _Team;

  factory Team.fromJson(Map<String, dynamic> json) => _$TeamFromJson(json);
}

@freezed
sealed class Local with _$Local {
  const factory Local({required String localName}) = _Local;
  Map<String, dynamic> toJson() => {};
}
''',
    };
    expect(namesOf(files, 'Player'), {
      'userId': 'uid',
      'bestRating': 'best_rating',
      'seen': false,
    });
    expect(namesOf(files, 'Team'), {'teamName': 'TeamName'});
    expect(namesOf(files, 'Local'), isEmpty);
  });
}
