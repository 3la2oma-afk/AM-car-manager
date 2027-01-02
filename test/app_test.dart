import 'dart:convert';
import 'dart:io';

import 'package:am_car_manager/database.dart';
import 'package:am_car_manager/main.dart';
import 'package:am_car_manager/splash.dart';
import 'package:am_car_manager/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// يتجاهل غياب إضافات أندرويد فقط؛ أي خطأ آخر يُفشل الاختبار.
void ignoreMissingPlugins() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exception is MissingPluginException) return;
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}

Widget app(Widget home) => MaterialApp(
      theme: buildTheme(),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: home,
    );

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// يفتح الرئيسية وينتظر تحميل البيانات (يحتاج وقتاً حقيقياً).
Future<void> openHome(WidgetTester tester) async {
  await tester.pumpWidget(app(const HomePage()));
  for (var i = 0;
      i < 50 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(CircularProgressIndicator), findsNothing);
  await settle(tester);
}

void phone(WidgetTester tester, double height) {
  tester.view.physicalSize = Size(360, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    for (final name in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      binding.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
    final loader = FontLoader('Cairo');
    for (final f in ['Regular', 'Bold']) {
      loader.addFont(File('assets/fonts/Cairo-$f.ttf')
          .readAsBytes()
          .then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    RecordStore.testPath = inMemoryDatabasePath;
  });

  setUp(() async {
    await RecordStore.close();
    final now = DateTime.now().toIso8601String();
    SharedPreferences.setMockInitialValues({
      'currentKm': 1000,
      'nextOilKm': 1200,
      'expenses': jsonEncode([
        {'category': 'غسيل السيارة', 'amount': 50000, 'date': now, 'notes': 'غسلة'},
      ]),
    });
  });

  testWidgets('entry screen has no welcome word and fits a phone',
      (tester) async {
    ignoreMissingPlugins();
    phone(tester, 640);
    await tester.pumpWidget(app(const Scaffold(body: SplashView(accent: Colors.orange))));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.text('أهلاً بك'), findsNothing);
  });

  testWidgets('home, adding fuel and oil change, records', (tester) async {
    ignoreMissingPlugins();
    SharedPreferences.setMockInitialValues({'currentKm': 1000, 'nextOilKm': 1200});
    phone(tester, 2200);
    await openHome(tester);
    expect(find.text('تعبئة الوقود'), findsOneWidget);
    expect(find.text('مصاريف أخرى'), findsOneWidget);

    await tester.tap(find.text('تعبئة وقود'));
    await settle(tester);
    expect(find.text('الفئة'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'كمية الوقود (ليتر)'), '10');
    await tester.enterText(
        find.widgetWithText(TextField, 'سعر الليتر بالليرة الجديدة'), '1,000');
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await settle(tester);

    final saved = await RecordStore.load(maintenance: false);
    expect(saved.single['amount'], 10000);
    expect(saved.single['liters'], 10);

    await tester.tap(find.text('إضافة صيانة'));
    await settle(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'التكلفة بالليرة الجديدة'), '700');
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await settle(tester);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('nextOilKm'), 6000);

    // القيد الثالث في التجربة يطلب الاشتراك.
    await tester.tap(find.text('تعبئة وقود'));
    await settle(tester);
    expect(find.text('الاشتراك'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'إغلاق'));
    await settle(tester);

    await tester.tap(find.text('عرض جميع السجلات'));
    await settle(tester);
    for (final tab in ['الوقود', 'مصاريف أخرى', 'الصيانة', 'الكل']) {
      await tester.tap(find.widgetWithText(ChoiceChip, tab));
      await settle(tester);
    }
  });

  testWidgets('typing the total first is not overwritten by the price',
      (tester) async {
    ignoreMissingPlugins();
    SharedPreferences.setMockInitialValues({});
    phone(tester, 2200);
    await openHome(tester);
    await tester.tap(find.text('تعبئة وقود'));
    await settle(tester);
    final total =
        find.widgetWithText(TextField, 'إجمالي سعر الوقود بالليرة الجديدة');
    final price = find.widgetWithText(TextField, 'سعر الليتر بالليرة الجديدة');
    await tester.enterText(total, '100000');
    for (final typed in ['9', '90', '900', '9000']) {
      await tester.enterText(price, typed);
      await tester.pump();
    }
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await settle(tester);
    final saved = await RecordStore.load(maintenance: false);
    expect(saved.single['amount'], 100000);
    expect(saved.single['liters'], 11.11);
  });

  testWidgets('a deleted record can be brought back', (tester) async {
    ignoreMissingPlugins();
    phone(tester, 2200);
    await openHome(tester);
    // قائمة السجل نفسه، لا قائمة الشريط العلوي.
    await tester.tap(find.descendant(
        of: find.byType(ListTile), matching: find.byIcon(Icons.more_vert)));
    await settle(tester);
    await tester.tap(find.text('حذف').last);
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
    await settle(tester);
    var saved = await tester
        .runAsync(() => RecordStore.load(maintenance: false));
    expect(saved, isEmpty);
    await tester.tap(find.text('تراجع'));
    await settle(tester);
    saved = await tester.runAsync(() => RecordStore.load(maintenance: false));
    expect(saved!.single['amount'], 50000);
  });

  testWidgets('the current currency cannot be chosen again',
      (tester) async {
    ignoreMissingPlugins();
    phone(tester, 2200);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currency', 'new');
    await openHome(tester);
    await tester.tap(find.text('المزيد'));
    await settle(tester);
    await tester.tap(find.text('الإعدادات'));
    await settle(tester);
    await tester.tap(find.text('العملة'));
    await settle(tester);
    bool enabled(String name) => tester
        .widget<ListTile>(find.widgetWithText(ListTile, name))
        .enabled;
    expect(enabled('الليرة الجديدة'), isFalse);
    expect(enabled('الليرة القديمة'), isTrue);
  });

  testWidgets('small phone with large font does not overflow', (tester) async {
    ignoreMissingPlugins();
    phone(tester, 2600);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openHome(tester);
  });

  testWidgets('a new customer sees no oil warning',
      (tester) async {
    ignoreMissingPlugins();
    SharedPreferences.setMockInitialValues({});
    phone(tester, 2200);
    await openHome(tester);
    expect(find.textContaining('لم يُحدَّد موعد الزيت'), findsOneWidget);

    await tester.tap(find.text('تعبئة وقود'));
    await settle(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'كمية الوقود (ليتر)'), '10');
    await tester.enterText(
        find.widgetWithText(TextField, 'سعر الليتر بالليرة الجديدة'), '100');
    await tester.enterText(
        find.widgetWithText(TextField, 'قراءة العداد (اختياري)'), '150000');
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await settle(tester);
    expect(find.textContaining('تجاوزت'), findsNothing);
  });

  testWidgets('editing a mistyped oil change fixes the next date',
      (tester) async {
    ignoreMissingPlugins();
    SharedPreferences.setMockInitialValues({});
    phone(tester, 2200);
    await openHome(tester);
    final km = find.widgetWithText(TextField, 'قراءة العداد (اختياري)');

    await tester.tap(find.text('إضافة صيانة'));
    await settle(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'التكلفة بالليرة الجديدة'), '700');
    await tester.enterText(km, '1500000');
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await settle(tester);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('nextOilKm'), 1505000);

    await tester.tap(find.descendant(
        of: find.byType(ListTile), matching: find.byIcon(Icons.more_vert)));
    await settle(tester);
    await tester.tap(find.text('تعديل').last);
    await settle(tester);
    await tester.enterText(km, '150000');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ التعديل'));
    await settle(tester);
    expect(prefs.getInt('nextOilKm'), 155000);
    expect(prefs.getInt('currentKm'), 150000);
  });

  test('a dot between thousands is not a fraction in amounts', () {
    expect(parseAmount('50.000'), 50000);
    expect(parseAmount('12.5'), 12.5);
    expect(parseAmount('50,000'), 50000);
  });

  testWidgets('switching currency always converts', (tester) async {
    ignoreMissingPlugins();
    phone(tester, 2200);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currency', 'new');
    await openHome(tester);
    await tester.tap(find.text('المزيد'));
    await settle(tester);
    await tester.tap(find.text('الإعدادات'));
    await settle(tester);
    await tester.tap(find.text('العملة'));
    await settle(tester);
    await tester.tap(find.text('الليرة القديمة'));
    await settle(tester);
    expect(find.text('لا، الأرقام صحيحة'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'حوّل'));
    await settle(tester);
    final saved =
        await tester.runAsync(() => RecordStore.load(maintenance: false));
    expect(saved!.single['amount'], 5000000);
  });

  test('dates after the end of 2027 are refused', () {
    expect(isAfterLimit(DateTime(2027, 12, 31, 23, 59)), isFalse);
    expect(isAfterLimit(DateTime(2028, 1, 1)), isTrue);
  });

  test('refuses impossible numbers', () {
    expect(parseDecimal('Infinity'), isNull);
    expect(parseDecimal('NaN'), isNull);
    expect(parseDecimal('1e300'), isNull);
    expect(parseDecimal('50,000'), 50000);
  });

  test('version shown in the app matches pubspec', () {
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('version: $appVersion+'));
  });

  testWidgets('pages fit a small phone screen', (tester) async {
    ignoreMissingPlugins();
    phone(tester, 640);
    await openHome(tester);
    await tester.tap(find.text('المزيد'));
    await settle(tester);
    expect(find.text('دليل المستخدم'), findsOneWidget);
  });

  testWidgets('records from the old version move into the database',
      (tester) async {
    ignoreMissingPlugins();
    phone(tester, 640);
    await openHome(tester);
    final moved = await tester.runAsync(
        () => RecordStore.load(maintenance: false));
    expect(moved!.single['amount'], 50000);
  });
}
