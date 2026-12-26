import 'package:am_car_manager/license.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('trial allows two records and deleting does not reset it', () async {
    SharedPreferences.setMockInitialValues({});
    final license = await License.load(await SharedPreferences.getInstance());
    expect(license.canWrite(editing: false), isTrue);
    await license.noteRecords(2);
    await license.noteRecords(0);
    expect(license.canWrite(editing: false), isFalse);
    expect(license.canWrite(editing: true), isTrue);
  });

  const code = 'Yah-7UrJcqObcGH3Psye6L-VaiJhF6dhGSkpV_pu5hJFpq9kVG9H0o4liYdqSUM86xNO_G2kPWmwYst2OAGfBXgD';

  test('accepts a code made by the seller tool', () async {
    expect(await verifyCode(code, 'test-device'), 25000);
  });

  test('rejects the code on another device', () async {
    expect(await verifyCode(code, 'other-device'), isNull);
  });
}
