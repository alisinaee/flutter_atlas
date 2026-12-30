import 'package:flutter_atlas/src/code/feature_grouping.dart';
import 'package:test/test.dart';

void main() {
  test('joins one feature from every layer folder', () {
    const screens = {
      'lib/ui/car_loan/start/start_screen.dart',
      'lib/ui/card/card_screen.dart',
    };
    final areas = groupByFeature([
      ...screens,
      'lib/controller/car_loan/start_controller.dart',
      'lib/model/process/car_loan/request/ask.dart',
      'lib/service/car_loan_services.dart',
      'lib/service/core/client.dart',
      'lib/util/date_util.dart',
      'lib/main.dart',
    ], screens);
    expect(areas.values.where((name) => name == 'car_loan'), hasLength(4));
    expect(areas['lib/service/core/client.dart'], 'core');
    expect(areas['lib/util/date_util.dart'], 'util');
    expect(areas['lib/main.dart'], 'app start');
  });

  test('looks inside a folder that only wraps an architecture', () {
    const screen =
        'lib/rebuild/features/bill/presentation/pages/bill_page.dart';
    final areas = groupByFeature(
      [screen, 'lib/rebuild/core/theme/colors.dart'],
      {screen},
    );
    expect(areas[screen], 'bill');
    expect(areas['lib/rebuild/core/theme/colors.dart'], 'core');
  });

  test('splits a folder that holds many features', () {
    final files = [
      for (final name in ['a', 'b', 'c', 'd'])
        for (var i = 0; i < 25; i++) 'lib/ui/process/$name/file$i.dart',
    ];
    expect(groupByFeature(files, {files.first}).values.toSet(), {
      'a',
      'b',
      'c',
      'd',
    });
  });
}
