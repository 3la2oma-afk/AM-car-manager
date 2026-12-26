import 'package:am_car_manager/currency.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converting to new and back keeps the amounts', () {
    final records = <Map<String, dynamic>>[
      {'amount': 150050, 'literPrice': 11555, 'km': 90000},
    ];
    convertRecords(records, toNew: true);
    expect(records.first['amount'], 1500.5);
    expect(records.first['literPrice'], 115.55);
    expect(records.first['km'], 90000);
    convertRecords(records, toNew: false);
    expect(records.first['amount'], 150050);
    expect(records.first['literPrice'], 11555);
  });
}
