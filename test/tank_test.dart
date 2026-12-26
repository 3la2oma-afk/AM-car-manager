import 'package:am_car_manager/tank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the tank keeps rising with no limit', () {
    expect(tankLevel(0), 0);
    expect(tankLevel(10), 0.04);
    expect(tankLevel(10000), 0.5);
    expect(tankLevel(2000000) > tankLevel(200000), isTrue);
    expect(tankLevel(2000000) < 1, isTrue);
  });
}
