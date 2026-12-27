import 'dart:convert';
import 'dart:io';

import 'package:am_car_manager/main.dart';
import 'package:am_car_manager/splash.dart';
import 'package:am_car_manager/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  });

  setUp(() {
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

    var prefs = await SharedPreferences.getInstance();
    var saved = jsonDecode(prefs.getString('expenses')!) as List;
    expect(saved.first['amount'], 10000);

    await tester.tap(find.text('إضافة صيانة'));
    await settle(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'التكلفة بالليرة الجديدة'), '700');
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await settle(tester);
    prefs = await SharedPreferences.getInstance();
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

  testWidgets('pages fit a small phone screen', (tester) async {
    ignoreMissingPlugins();
    phone(tester, 640);
    await openHome(tester);
    await tester.tap(find.text('المزيد'));
    await settle(tester);
    expect(find.text('دليل المستخدم'), findsOneWidget);
  });
}
