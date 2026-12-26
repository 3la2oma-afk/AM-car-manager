import 'package:am_car_manager/odometer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('deleting the latest record returns to the one before', () {
    expect(
        rollbackOdometer(
            current: 300, before: [300, 200], after: [200], manual: 100),
        200);
    expect(
        rollbackOdometer(current: 200, before: [200], after: [], manual: 100),
        100);
  });

  test('deleting an older record changes nothing', () {
    expect(
        rollbackOdometer(
            current: 300, before: [300, 200], after: [300], manual: 100),
        300);
  });

  test('keeps the reading when nothing earlier is known', () {
    expect(rollbackOdometer(current: 300, before: [300], after: []), 300);
  });
}
