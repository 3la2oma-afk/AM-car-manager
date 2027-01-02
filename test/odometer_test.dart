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

  test('a new oil change moves the next one, an old entry does not', () {
    expect(nextOilAfterChange(current: 1000, km: 1200, every: 5000), 6200);
    expect(nextOilAfterChange(current: 1000, every: 5000), 6000);
    // سُجل الوقود بعداد أحدث قبل تسجيل تغيير الزيت.
    expect(nextOilAfterChange(current: 50300, km: 50000, every: 5000), 55000);
    expect(nextOilAfterChange(current: 50300, km: 10000, every: 5000), isNull);
    expect(
        nextOilAfterChange(
            current: 50300, km: 48000, every: 5000, lastOilKm: 50000),
        isNull);
  });

  test('deleting the oil change restores the earlier date', () {
    final record = {'nextOil': 6200, 'prevNextOil': 5000};
    expect(undoOilChange(6200, record), 5000);
    expect(undoOilChange(9000, record), 9000);
  });

  test('correcting the oil change record moves the next date', () {
    final record = {'km': 1500000, 'nextOil': 1505000, 'oilEvery': 5000};
    expect(
        correctedNextOil(
            nextOil: 1505000, record: record, km: 150000, every: 5000),
        155000);
    // الموعد تغير بعده، فلا يلمسه هذا القيد.
    expect(
        correctedNextOil(
            nextOil: 9000, record: record, km: 150000, every: 5000),
        isNull);
    expect(oilIntervalOf({'km': 1000, 'nextOil': 4000}), 3000);
  });

  test('no next date without any odometer reading', () {
    expect(nextOilAfterChange(current: 0, every: 5000), isNull);
  });
}
