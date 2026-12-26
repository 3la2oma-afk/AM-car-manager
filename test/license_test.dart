import 'package:am_car_manager/license.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const code = 'Yah-7UrJcqObcGH3Psye6L-VaiJhF6dhGSkpV_pu5hJFpq9kVG9H0o4liYdqSUM86xNO_G2kPWmwYst2OAGfBXgD';

  test('accepts a code made by the seller tool', () async {
    expect(await verifyCode(code, 'test-device'), 25000);
  });

  test('rejects the code on another device', () async {
    expect(await verifyCode(code, 'other-device'), isNull);
  });
}
