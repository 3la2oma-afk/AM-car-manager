import 'package:am_car_manager/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    RecordStore.testPath = inMemoryDatabasePath;
  });
  setUp(RecordStore.close);

  test('keeps every field and number type', () async {
    expect(await RecordStore.isFilled(), isFalse);
    final fuel = {
      'category': 'وقود السيارة',
      'amount': 50000,
      'km': null,
      'date': '2026-12-01T10:00:00.000',
      'liters': 12.5,
      'literPrice': 4000,
      'notes': 'محطة',
    };
    final oil = {
      'type': 'تغيير زيت',
      'amount': 700.5,
      'km': 1000,
      'date': '2026-12-02T10:00:00.000',
      'notes': '',
      'nextOil': 6000,
      'prevNextOil': 1200,
    };
    await RecordStore.save([fuel], [oil]);
    expect(await RecordStore.isFilled(), isTrue);
    final expenses = await RecordStore.load(maintenance: false);
    expect(expenses, [fuel]);
    expect(expenses.single['amount'], isA<int>());
    expect(await RecordStore.load(maintenance: true), [oil]);
  });

  test('ten thousand records stay complete and in order', () async {
    final many = [
      for (var i = 0; i < 10000; i++)
        <String, dynamic>{
          'category': 'أخرى',
          'amount': i + 1,
          'km': i,
          'date': '2026-01-01T00:00:00.000',
        },
    ];
    await RecordStore.save(many, []);
    expect(await RecordStore.load(maintenance: false), many);
  });

  test('a failed save keeps the old records', () async {
    final good = <String, dynamic>{
      'category': 'أخرى',
      'amount': 5,
      'km': null,
      'date': '2026-01-01T00:00:00.000',
    };
    await RecordStore.save([good], []);
    await expectLater(
        RecordStore.save([
          {...good, 'bad': Object()},
        ], []),
        throwsA(anything));
    expect(await RecordStore.load(maintenance: false), [good]);
  });
}
