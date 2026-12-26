import 'package:am_car_manager/tank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the tank fills gradually against its capacity', () {
    expect(tankLevel(0, 0, 20000), 0);
    expect(tankLevel(5000, 5000, 20000), 0.25);
    expect(tankLevel(10, 10, 20000), 0.03);
    expect(tankCapacity(30000, 20000), 40000);
    expect(tankLevel(30000, 30000, 20000), 0.75);
  });
}
