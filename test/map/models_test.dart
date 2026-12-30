import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test(
    'extracts @freezed redirecting factory fields and shorthand fromJson',
    () {
      final map = mapOfProject({
        'pubspec.yaml': 'name: demo\n',
        'lib/user.dart': r'''
@freezed
sealed class Player with _$Player {
  const factory Player({
    required String id,
    required String username,
    int? rating,
  }) = _Player;

  factory fromJson(Map<String, dynamic> json) => _$PlayerFromJson(json);
}
''',
      });

      final models = listOf(map, 'models');
      final player = models.firstWhere((m) => m['n'] == 'Player');
      final fields = [for (final f in player['fl'] as List) (f as List).first];
      expect(fields, containsAll(['id', 'username', 'rating']));
    },
  );

  test(
    'extracts toJson DTOs and plain DTO classes referenced by API calls',
    () {
      final map = mapOfProject({
        'pubspec.yaml': 'name: demo\n',
        'lib/dto.dart': r'''
class LoginPayload {
  LoginPayload({required this.email, required this.password});
  final String email;
  final String password;
  Map<String, dynamic> toJson() => {'email': email, 'password': password};
}

class ArtifactInfo {
  ArtifactInfo({required this.id, required this.title});
  final String id;
  final String title;
}
''',
        'lib/api.dart': r'''
import 'package:dio/dio.dart';
import 'dto.dart';

class Api {
  final Dio dio = Dio();
  Future<ArtifactInfo> fetch(String id) async {
    final r = await dio.get('/artifacts/$id');
    return ArtifactInfo(id: id, title: r.data.toString());
  }
}
''',
      });

      final modelNames = [for (final m in listOf(map, 'models')) m['n']];
      expect(modelNames, containsAll(['LoginPayload', 'ArtifactInfo']));
    },
  );
}
