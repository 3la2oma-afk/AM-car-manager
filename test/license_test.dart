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

  test('old code cannot undo the clock protection', () async {
    // التطبيق رأى يوماً بعد انتهاء الرمز ثم أُرجع تاريخ الهاتف.
    SharedPreferences.setMockInitialValues({'bestExpiry': 25000, 'lastDay': 26000});
    final prefs = await SharedPreferences.getInstance();
    final license = License.forTest(prefs, 'test-device');
    expect(await license.activate(code), isFalse);
    expect(prefs.getInt('lastDay'), 26000);
  });

  test('a newer code fixes a wrong phone date', () async {
    SharedPreferences.setMockInitialValues({'lastDay': 26000});
    final prefs = await SharedPreferences.getInstance();
    final license = License.forTest(prefs, 'test-device');
    expect(await license.activate(code), isTrue);
    expect(license.active, isTrue);
    expect(prefs.getInt('lastDay'), dayNumber(DateTime.now()));
    // إدخال الرمز نفسه مرة ثانية مقبول ما دام سارياً.
    expect(await license.activate(code), isTrue);
  });

  test('rejects the code on another device', () async {
    expect(await verifyCode(code, 'other-device'), isNull);
  });
}
