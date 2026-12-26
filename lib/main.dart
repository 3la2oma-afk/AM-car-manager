import 'dart:math';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'currency.dart';
import 'drift.dart';
import 'guide.dart';
import 'license.dart';
import 'odometer.dart';
import 'tank.dart';
import 'theme.dart';
import 'reminders.dart';

const String logoAsset = '1797995880145.png';

const List<String> expenseCategories = [
  'وقود السيارة',
  'غسيل السيارة',
  'التأمين',
  'المخالفات المرورية',
  'تجديد الميكانيك',
  'أخرى',
];

const List<String> maintenanceTypes = [
  'تغيير زيت',
  'تغيير فلاتر',
  'صيانة ميكانيكية',
  'صيانة كهربائية',
  'إصلاح المحرك',
  'إصلاح الفرامل',
  'إصلاح نظام التعليق',
  'صيانة الإطارات',
  'صيانة التكييف',
  'صيانة دورية',
  'أخرى',
];

// يحوّل الأرقام العربية والفارسية ويزيل فواصل الآلاف.
String normalizeDigits(String text) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  var t = text;
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
  }
  return t.replaceAll('٫', '.').replaceAll('٬', '').trim();
}

int? parseInteger(String text) => int.tryParse(
    normalizeDigits(text).replaceAll(RegExp(r'[\s,،]'), ''));

double? parseDecimal(String text) => double.tryParse(
    normalizeDigits(text).replaceAll('،', '.').replaceAll(',', '.'));

/// true = الليرة الجديدة.
bool newCurrency = true;
String get currencyName => newCurrency ? 'الجديدة' : 'القديمة';
String get currencyShort => newCurrency ? 'ليرة جديدة' : 'ليرة قديمة';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final prefs = await SharedPreferences.getInstance();
    paletteIndex =
        (prefs.getInt('palette') ?? 0).clamp(0, palettes.length - 1).toInt();
    darkMode = prefs.getBool('darkMode') ?? false;
  } catch (_) {}
  runApp(const AMApp());
}

class AMApp extends StatelessWidget {
  const AMApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: themeChanges,
      builder: (context, _, __) => MaterialApp(
      title: 'A.M Car Manager',
      debugShowCheckedModeBanner: false,
      // يجعل النوافذ المنبثقة والصفحات كلها من اليمين إلى اليسار.
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      theme: buildTheme(),
      home: const Directionality(
        textDirection: TextDirection.rtl,
      child: SplashPage(),  
      ),
      ),
    );
  }
}
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}


class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();

    Future.delayed(const Duration(seconds: 4), () {
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const Directionality(
            textDirection: TextDirection.rtl,
            child: HomePage(),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF123B68), amColor],
          ),
        ),
        child: SafeArea(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOut,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: DriftingLogo(),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Text(
                    'سيارتك بتحبك… بس بتحب مصرياتك أكتر! 💸🤣',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
class _Record {
  final bool maintenance;
  final int index;
  final Map<String, dynamic> data;
  final DateTime date;

  const _Record({
    required this.maintenance,
    required this.index,
    required this.data,
    required this.date,
  });

  double get amount => (data['amount'] as num?)?.toDouble() ?? 0;
  String get title => maintenance
      ? '${data['type'] ?? 'صيانة'}'
      : '${data['category'] ?? 'مصروف'}';
  String get notes => '${data['notes'] ?? ''}';
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  SharedPreferences? prefs;
  License? license;
  bool backupOverdue = false;
  bool loading = true;
  OverlayEntry? _logoPreviewEntry;
   
  String? loadError;

  String carType = '';
  String plate = '';
  String photoPath = '';
  int currentKm = 0;
  int? manualKm;
  List<int> _savedKms = [];
  /// مبلغ الخزان الممتلئ بالليرة الجديدة.
  int tankFull = defaultTankFull;
  int nextOilKm = 5000;
  String oilAlertSoundPath = '';

  List<Map<String, dynamic>> expenses = [];
  List<Map<String, dynamic>> maintenanceRecords = [];

  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
List<DateTime> comparisonMonths = [];
  final NumberFormat money = NumberFormat('#,##0.##', 'en_US');
  final DateFormat dateFormat = DateFormat('yyyy-MM-dd');

    bool oilAlertMuted = false;
  bool _oilAlertPlayed = false;
  final AudioPlayer _oilAudioPlayer = AudioPlayer();

  

  String monthLabel(DateTime d) {
    const months = [
      'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
      'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
    ];
    return '${months[d.month - 1]} ${d.year}';
  }

  bool sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;
  String monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

  List<Map<String, dynamic>> get filteredExpenses => expenses.where((e) {
        final d = DateTime.tryParse('${e['date'] ?? ''}');
        return d != null && sameMonth(d, selectedMonth);
      }).toList();

  List<Map<String, dynamic>> get filteredMaintenance =>
      maintenanceRecords.where((e) {
        final d = DateTime.tryParse('${e['date'] ?? ''}');
        return d != null && sameMonth(d, selectedMonth);
      }).toList();

  double get total => filteredExpenses.fold<double>(
        0, (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0));

  double get monthlyMaintenanceTotal => filteredMaintenance.fold<double>(
        0, (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0));

  double get monthlyGrandTotal => total + monthlyMaintenanceTotal;

  double get fuelTotal => filteredExpenses
      .where((e) => ['وقود السيارة', 'وقود'].contains('${e['category'] ?? ''}'))
      .fold<double>(0, (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0));

  List<_Record> get monthlyRecords {
    final result = <_Record>[];
    for (var i = 0; i < expenses.length; i++) {
      final item = expenses[i];
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      if (d != null && sameMonth(d, selectedMonth)) {
        result.add(_Record(maintenance: false, index: i, data: item, date: d));
      }
    }
    for (var i = 0; i < maintenanceRecords.length; i++) {
      final item = maintenanceRecords[i];
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      if (d != null && sameMonth(d, selectedMonth)) {
        result.add(_Record(maintenance: true, index: i, data: item, date: d));
      }
    }
    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  List<_Record> get allRecordsSorted {
    final result = <_Record>[];
    for (var i = 0; i < expenses.length; i++) {
      final item = expenses[i];
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      if (d != null) result.add(_Record(maintenance: false, index: i, data: item, date: d));
    }
    for (var i = 0; i < maintenanceRecords.length; i++) {
      final item = maintenanceRecords[i];
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      if (d != null) result.add(_Record(maintenance: true, index: i, data: item, date: d));
    }
    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  @override
void initState() {
  super.initState();
  WidgetsBinding.instance.addObserver(this);
  loadData();
}  

  void _showLogoPreview() {
    if (_logoPreviewEntry != null) return;

    _logoPreviewEntry = OverlayEntry(
      builder: (context) => Positioned.fill(
        child: IgnorePointer(
          child: Material(
            color: Colors.black26,
            child: Center(
              child: Image.asset(
                logoAsset,
                width: 240,
                height: 240,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.directions_car, size: 120),
              ),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_logoPreviewEntry!);
  }

  void _hideLogoPreview() {
    _logoPreviewEntry?.remove();
    _logoPreviewEntry = null;
  }

  Future<void> loadData() async {
    try {
      prefs = await SharedPreferences.getInstance();
      carType = prefs!.getString('carType') ?? '';
      plate = prefs!.getString('plate') ?? '';
      photoPath = prefs!.getString('photoPath') ?? '';
      newCurrency = prefs!.getString('currency') != 'old';
      currentKm = prefs!.getInt('currentKm') ?? 0;
      nextOilKm = prefs!.getInt('nextOilKm') ?? 5000;
      oilAlertSoundPath = prefs!.getString('oilAlertSoundPath') ?? '';
      oilAlertMuted = false;

      expenses = await _readList('expenses');
      maintenanceRecords = await _readList('maintenanceRecords');
    } catch (e) {
      loadError = 'تعذر قراءة بعض البيانات: $e';
    }

    try {
      prefs ??= await SharedPreferences.getInstance();
      manualKm = prefs!.getInt('manualKm');
      tankFull = prefs!.getInt('tankFull') ?? defaultTankFull;
      _savedKms = recordKms([...expenses, ...maintenanceRecords]);
      license = await License.load(prefs!);
      await license!.noteRecords(expenses.length + maintenanceRecords.length);
    } catch (e) {
      loadError = 'تعذر التحقق من الاشتراك: $e';
    }

    if (!mounted) return;
    setState(() {
      selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
      final months = availableMonths;
      comparisonMonths = months.take(3).toList();
      loading = false;
    });
    _checkOilAlert();
    unawaited(_startReminders());
  }

  Future<List<Map<String, dynamic>>> _readList(String key) async {
    final raw = prefs!.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      await prefs!.setString(
        'recovery_${key}_${DateTime.now().millisecondsSinceEpoch}',
        raw,
      );
      loadError = 'تعذرت قراءة بعض السجلات. حُفظت البيانات الأصلية '
          'وتُرفق مع النسخة الاحتياطية.';
      return [];
    }
  }

  bool get _oilDue => nextOilKm > 0 && nextOilKm - currentKm <= 500;

  Future<void> _startReminders() async {
    try {
      final overdue = await Reminders.backupOverdue(prefs!);
      if (mounted) setState(() => backupOverdue = overdue);
      await Reminders.init();
      await Reminders.sync(oilDue: _oilDue);
    } catch (_) {}
  }

  Future<void> _backupDone() async {
    await Reminders.backupDone(prefs!);
    if (mounted) setState(() => backupOverdue = false);
  }

  Future<void> saveData() async {
    prefs ??= await SharedPreferences.getInstance();
    final kms = recordKms([...expenses, ...maintenanceRecords]);
    final km = rollbackOdometer(
        current: currentKm, before: _savedKms, after: kms, manual: manualKm);
    _savedKms = kms;
    if (km != currentKm) {
      currentKm = km;
      _oilAlertPlayed = false;
      if (mounted) setState(() {});
    }
    if (manualKm != null) await prefs!.setInt('manualKm', manualKm!);
    await prefs!.setString('carType', carType);
    await prefs!.setString('plate', plate);
    await prefs!.setString('photoPath', photoPath);
    await prefs!.setInt('currentKm', currentKm);
    await prefs!.setInt('nextOilKm', nextOilKm);
    await prefs!.setBool('oilAlertMuted', oilAlertMuted);
    await prefs!.setString('oilAlertSoundPath', oilAlertSoundPath);
    await prefs!.setString('expenses', jsonEncode(expenses));
    await prefs!.setString('maintenanceRecords', jsonEncode(maintenanceRecords));
    await license?.noteRecords(expenses.length + maintenanceRecords.length);
    await Reminders.sync(oilDue: _oilDue);
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _playOilAlert() async {
  if (oilAlertSoundPath.isEmpty) return;

  try {
    await _oilAudioPlayer.stop();
    await _oilAudioPlayer.setVolume(1.0);
    await _oilAudioPlayer.play(
      DeviceFileSource(oilAlertSoundPath),
    );
  } catch (_) {
    message('تعذر تشغيل الصوت المختار');
  }
}
      
  

void _checkOilAlert() {
  if (!mounted || loading || _oilAlertPlayed) return;

  final remaining = nextOilKm - currentKm;

  if (remaining <= 500) {
    _oilAlertPlayed = true;
    unawaited(_playOilAlert());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      message(remaining < 0
          ? 'تنبيه: تجاوزت موعد تغيير الزيت'
          : remaining == 0
              ? 'حان موعد تغيير الزيت'
              : 'اقترب موعد تغيير الزيت: المتبقي $remaining كم');
    });
  }
}  

Future<void> silenceOilAlert() async {
  try {
    await _oilAudioPlayer.stop();
    if (!mounted) return;

    setState(() {
      _oilAlertPlayed = true;
      oilAlertMuted = false;
    });

    await saveData();
    message('تم إيقاف صوت تنبيه الزيت الحالي');
  } catch (_) {
    message('تعذر إيقاف الصوت');
  }
}  
  
  Future<void> chooseOilAlertSound() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.audio,
      );

      if (picked == null || picked.files.isEmpty) return;

      final sourcePath = picked.files.single.path;
      if (sourcePath == null) {
        message('تعذر الوصول إلى ملف الصوت');
        return;
      }

      final appDir = await getApplicationDocumentsDirectory();
      final soundDir = Directory('${appDir.path}/sounds');

      if (!await soundDir.exists()) {
        await soundDir.create(recursive: true);
      }

      final originalName = picked.files.single.name;
      final extension = originalName.contains('.')
          ? originalName.split('.').last
          : 'mp3';

      final savedFile = File(
        '${soundDir.path}/oil_alert_${DateTime.now().millisecondsSinceEpoch}.$extension',
      );

      await File(sourcePath).copy(savedFile.path);

      await _oilAudioPlayer.stop();

      setState(() {
        oilAlertSoundPath = savedFile.path;
      });

      await saveData();

      message('تم اختيار صوت التنبيه وحفظه');
    } catch (_) {
      message('تعذر اختيار ملف الصوت');
    }
  }

  Future<void> testOilAlertSound() async {
    if (oilAlertSoundPath.isEmpty) {
      message('اختر صوت التنبيه أولاً');
      return;
    }

    try {
      final soundFile = File(oilAlertSoundPath);

      if (!await soundFile.exists()) {
        message('ملف الصوت غير موجود، اختر صوتاً جديداً');
        return;
      }

      await _oilAudioPlayer.stop();
      await _oilAudioPlayer.setVolume(1.0);
      await _oilAudioPlayer.play(
        DeviceFileSource(oilAlertSoundPath),
      );
    } catch (_) {
      message('تعذر تشغيل الصوت المختار');
    }
  }
    Future<void> stopOilAlertSound() async {
    try {
      await _oilAudioPlayer.stop();
      message('تم إيقاف صوت التنبيه');
    } catch (_) {
      message('تعذر إيقاف الصوت');
    }
  }

  Future<void> removeOilAlertSound() async {
    try {
      await _oilAudioPlayer.stop();

      if (oilAlertSoundPath.isNotEmpty) {
        final appDir = await getApplicationDocumentsDirectory();
        final soundDir = Directory('${appDir.path}/sounds');
        final selectedFile = File(oilAlertSoundPath);

        if (await selectedFile.exists() &&
            selectedFile.parent.path == soundDir.path) {
          await selectedFile.delete();
        }
      }

      setState(() {
        oilAlertSoundPath = '';
      });

      await saveData();

      message('تم حذف صوت التنبيه المختار');
    } catch (_) {
      message('تعذر حذف صوت التنبيه');
    }
  }
    

  void showUsageGuide() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const GuidePage()));
  }

  Future<void> editCar() async {
    final type = TextEditingController(text: carType);
    final number = TextEditingController(text: plate);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بيانات السيارة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: type, decoration: const InputDecoration(labelText: 'نوع السيارة')),
          const SizedBox(height: 12),
          TextField(controller: number, decoration: const InputDecoration(labelText: 'رقم اللوحة')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (result == true && mounted) {
      setState(() {
        carType = type.text.trim();
        plate = number.text.trim();
      });
      await saveData();
      message('تم حفظ بيانات السيارة');
    }
    type.dispose();
    number.dispose();
  }

  Future<void> editOdometer() async {
    final current = TextEditingController(text: '$currentKm');
    final next = TextEditingController(text: '$nextOilKm');
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('عداد السيارة والزيت'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: current, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'العداد الحالي (كم)')),
          const SizedBox(height: 12),
          TextField(controller: next, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'عداد تغيير الزيت القادم')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (result == true && mounted) {
      final c = parseInteger(current.text);
      final n = parseInteger(next.text);
      if (c == null || n == null || c < 0 || n < 0) {
        message('يرجى إدخال أرقام صحيحة');
      } else {
        setState(() {
          currentKm = c;
          manualKm = c;
          nextOilKm = n;
          _oilAlertPlayed = false;
          oilAlertMuted = false;
        });
        await saveData();
        _checkOilAlert();
        message('تم حفظ بيانات العداد');
      }
    }
    current.dispose();
    next.dispose();
  }

  Future<DateTime?> _pickDate(DateTime initial) {
  final first = DateTime(2000);
  final last = DateTime(2100, 12, 31);

  final safeInitial = initial.isAfter(last)
      ? last
      : initial.isBefore(first)
          ? first
          : initial;

  return showDatePicker(
    context: context,
    initialDate: safeInitial,
    firstDate: first,
    lastDate: last,
  );
}
        

  bool _canWrite({required bool editing}) {
    if (license?.canWrite(editing: editing) ?? false) return true;
    showSubscription();
    return false;
  }

  Future<void> showSubscription() async {
    final lic = license;
    if (lic == null) {
      message('تعذر التحقق من الاشتراك، أعد فتح التطبيق');
      return;
    }
    final code = TextEditingController();
    final expiry = DateTime.fromMillisecondsSinceEpoch(
      lic.expiryDay * 86400000,
      isUtc: true,
    );
    final status = !lic.subscribed
        ? 'نسخة تجريبية: متبقي ${lic.trialLeft} من $trialRecords قيود. '
            'اشترك لإضافة قيود بلا حدود.'
        : !lic.active
            ? 'انتهى الاشتراك. يمكنك عرض بياناتك وتصديرها.'
            : 'اشتراكك صالح حتى ${dateFormat.format(expiry)} '
                '(${lic.daysLeft} يوم)';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الاشتراك'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(status),
            const SizedBox(height: 12),
            const Text('رقم جهازك، أرسله للبائع:'),
            SelectableText(
              lic.deviceId,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: lic.deviceId));
                message('تم نسخ رقم الجهاز');
              },
              icon: const Icon(Icons.copy),
              label: const Text('نسخ الرقم'),
            ),
            TextField(
              controller: code,
              maxLines: 3,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الصق رمز التجديد'),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await lic.activate(code.text);
              if (!ctx.mounted) return;
              if (!ok) {
                message('الرمز غير صحيح أو منتهٍ أو لجهاز آخر');
                return;
              }
              Navigator.pop(ctx);
              if (mounted) setState(() {});
              message('تم تفعيل الاشتراك');
            },
            child: const Text('تفعيل'),
          ),
        ],
      ),
    );
  }

  Future<void> _setLook({int? palette, bool? dark}) async {
    paletteIndex = palette ?? paletteIndex;
    darkMode = dark ?? darkMode;
    themeChanges.value++;
    if (mounted) setState(() {});
    prefs ??= await SharedPreferences.getInstance();
    await prefs!.setInt('palette', paletteIndex);
    await prefs!.setBool('darkMode', darkMode);
  }

  Future<void> showSettings() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => SimpleDialog(
          title: const Text('الإعدادات'),
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode),
              title: const Text('الوضع الليلي'),
              value: darkMode,
              onChanged: (v) {
                _setLook(dark: v);
                refresh(() {});
              },
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              child: Text('لون التطبيق'),
            ),
            for (var i = 0; i < palettes.length; i++)
              ListTile(
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: palettes[i].primary,
                  child: CircleAvatar(
                      radius: 7, backgroundColor: palettes[i].accent),
                ),
                title: Text(palettes[i].name),
                trailing: paletteIndex == i ? const Icon(Icons.check) : null,
                onTap: () {
                  _setLook(palette: i);
                  refresh(() {});
                },
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.payments),
              title: const Text('العملة'),
              subtitle: Text(currencyShort),
              onTap: () {
                Navigator.pop(ctx);
                chooseCurrency();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> editTankFull() async {
    final field = TextEditingController(
        text: '${newCurrency ? tankFull : tankFull * oldPerNew}');
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('سعة خزان المقارنة'),
        content: TextField(
          controller: field,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: 'المبلغ الذي يملأ الخزان ($currencyShort)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, parseInteger(field.text)),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (value == null || value <= 0 || !mounted) return;
    setState(() =>
        tankFull = newCurrency ? value : max(1, value ~/ oldPerNew));
    prefs ??= await SharedPreferences.getInstance();
    await prefs!.setInt('tankFull', tankFull);
  }

  Future<void> chooseCurrency() async {
    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('العملة'),
        children: [
          for (final isNew in [true, false])
            ListTile(
              leading: Icon(newCurrency == isNew
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off),
              title: Text(isNew ? 'الليرة الجديدة' : 'الليرة القديمة'),
              onTap: () => Navigator.pop(ctx, isNew),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final hasRecords = expenses.isNotEmpty || maintenanceRecords.isNotEmpty;
    if (!hasRecords && choice == newCurrency) return;

    var convert = false;
    if (hasRecords) {
      final sample = ((expenses.isNotEmpty ? expenses : maintenanceRecords)
              .first['amount'] as num?) ??
          0;
      final converted = cleanAmount(
          choice ? sample / oldPerNew : (sample * oldPerNew).toDouble());
      final example =
          'مثال من سجلك: ${money.format(sample)} تصبح ${money.format(converted)}';
      final answer = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('المبالغ المسجلة سابقاً'),
          content: Text('${choice
              ? 'هل تريد تحويلها إلى الليرة الجديدة (القسمة على $oldPerNew)؟'
              : 'هل تريد تحويلها إلى الليرة القديمة (الضرب بـ $oldPerNew)؟'}'
              '\n\n$example'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لا، الأرقام صحيحة'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حوّل'),
            ),
          ],
        ),
      );
      if (answer == null || !mounted) return;
      convert = answer;
    }

    setState(() {
      if (convert) {
        convertRecords(expenses, toNew: choice);
        convertRecords(maintenanceRecords, toNew: choice);
      }
      newCurrency = choice;
    });
    prefs ??= await SharedPreferences.getInstance();
    await prefs!.setString('currency', choice ? 'new' : 'old');
    await saveData();
    message('العملة الآن: $currencyShort');
  }

  Future<void> addExpense({int? editIndex}) async {
    if (!_canWrite(editing: editIndex != null)) return;
    final old = editIndex == null ? null : expenses[editIndex];
    final amount = TextEditingController(text: old == null ? '' : '${old['amount'] ?? ''}');
    final liters = TextEditingController(text: old == null ? '' : '${old['liters'] ?? ''}');
    final literPrice = TextEditingController(text: old == null ? '' : '${old['literPrice'] ?? ''}');
    final km = TextEditingController(text: old == null ? '' : '${old['km'] ?? ''}');
    final notes = TextEditingController(text: old == null ? '' : '${old['notes'] ?? ''}');
    final oldCategory = '${old?['category'] ?? ''}';
    final categories = <String>[
      ...expenseCategories,
      if (oldCategory.isNotEmpty && !expenseCategories.contains(oldCategory)) oldCategory,
    ];
    String category = categories.contains(oldCategory) ? oldCategory : categories.first;
    DateTime date = DateTime.tryParse('${old?['date'] ?? ''}') ?? DateTime.now();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: Text(old == null ? 'إضافة مصروف' : 'تعديل المصروف'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: category,
            decoration: const InputDecoration(labelText: 'الفئة'),
            items: categories.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { if (v != null) refresh(() => category = v); },
          ),
          const SizedBox(height: 12),
          if (category == 'وقود السيارة') ...[
            TextField(
              controller: liters,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'كمية الوقود (ليتر)'),
              onChanged: (_) {
                final l = parseDecimal(liters.text);
                final p = parseDecimal(literPrice.text);
                if (l != null && l > 0 && p != null && p > 0) {
                  amount.text = cleanAmount(l * p).toString();
                  refresh(() {});
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: literPrice,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'سعر الليتر بالليرة $currencyName'),
              onChanged: (_) {
                final l = parseDecimal(liters.text);
                final p = parseDecimal(literPrice.text);
                final a = parseDecimal(amount.text);
                if (l != null && l > 0 && p != null && p > 0) {
                  amount.text = cleanAmount(l * p).toString();
                } else if (a != null && a > 0 && p != null && p > 0) {
                  liters.text = (a / p).toStringAsFixed(2);
                }
                refresh(() {});
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'إجمالي سعر الوقود بالليرة $currencyName'),
              onChanged: (_) {
                final a = parseDecimal(amount.text);
                final p = parseDecimal(literPrice.text);
                if (a != null && a > 0 && p != null && p > 0) {
                  liters.text = (a / p).toStringAsFixed(2);
                  refresh(() {});
                }
              },
            ),
            const SizedBox(height: 8),
            const Text('يمكنك إدخال الليترات وسعر الليتر لحساب الإجمالي، أو إدخال الإجمالي وسعر الليتر لحساب الليترات.'),
          ] else
            TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'المبلغ بالليرة $currencyName')),
          const SizedBox(height: 12),
          TextField(controller: km, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'قراءة العداد (اختياري)')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('التاريخ: ${dateFormat.format(date)}'),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async { final d = await _pickDate(date); if (d != null) refresh(() => date = d); },
          ),
          TextField(controller: notes, maxLines: 3,
              decoration: const InputDecoration(labelText: 'الوصف والملاحظات')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final parsed = parseDecimal(amount.text);
            final value = parsed == null ? null : cleanAmount(parsed);
            final kmText = km.text.trim();
            final kmValue = kmText.isEmpty ? null : parseInteger(kmText);
            final fuelLiters = parseDecimal(liters.text);
            final fuelPrice = parseDecimal(literPrice.text);
            if (value == null || value <= 0 || (kmText.isNotEmpty && (kmValue == null || kmValue < 0))) {
              message('تحقق من المبلغ وقراءة العداد');
              return;
            }
            if (category == 'وقود السيارة' &&
                (fuelLiters == null || fuelLiters <= 0 || fuelPrice == null || fuelPrice <= 0)) {
              message('أدخل كمية الوقود وسعر الليتر أو الإجمالي وسعر الليتر');
              return;
            }
            Navigator.pop(ctx, {
              'category': category, 'amount': value, 'km': kmValue,
              if (category == 'وقود السيارة') ...{
                'liters': fuelLiters,
                'literPrice': fuelPrice,
              },
              'date': date.toIso8601String(), 'notes': notes.text.trim(),
            });
          }, child: Text(old == null ? 'إضافة' : 'حفظ التعديل')),
        ],
      )),
    );

    if (result != null && mounted) {
      final enteredKm = result['km'] as int?;
      setState(() {
        if (editIndex == null) {
          expenses.insert(0, result);
        } else if (editIndex >= 0 && editIndex < expenses.length) {
          expenses[editIndex] = result;
        }
        if (enteredKm != null && enteredKm > currentKm) {
  manualKm ??= currentKm;
  currentKm = enteredKm;
  _oilAlertPlayed = false;
}
        final d = DateTime.parse(result['date'] as String);
        selectedMonth = DateTime(d.year, d.month);
      });
      await saveData();
      _checkOilAlert();
      message(old == null ? 'تمت إضافة المصروف' : 'تم تعديل المصروف');
    }
    amount.dispose(); liters.dispose(); literPrice.dispose(); km.dispose(); notes.dispose();
  }

  Future<void> addMaintenance({int? editIndex}) async {
    if (!_canWrite(editing: editIndex != null)) return;
    final old = editIndex == null ? null : maintenanceRecords[editIndex];
    final amount = TextEditingController(text: old == null ? '' : '${old['amount'] ?? ''}');
    final km = TextEditingController(text: old == null ? '' : '${old['km'] ?? ''}');
    final notes = TextEditingController(text: old == null ? '' : '${old['notes'] ?? ''}');
    final oldType = '${old?['type'] ?? ''}';
    final types = <String>[
      ...maintenanceTypes,
      if (oldType.isNotEmpty && !maintenanceTypes.contains(oldType)) oldType,
    ];
    String type = types.contains(oldType) ? oldType : types.first;
    DateTime date = DateTime.tryParse('${old?['date'] ?? ''}') ?? DateTime.now();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: Text(old == null ? 'إضافة صيانة' : 'تعديل الصيانة'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: type,
            decoration: const InputDecoration(labelText: 'نوع الصيانة'),
            items: types.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { if (v != null) refresh(() => type = v); },
          ),
          const SizedBox(height: 12),
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'التكلفة بالليرة $currencyName')),
          const SizedBox(height: 12),
          TextField(controller: km, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'قراءة العداد (اختياري)')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('التاريخ: ${dateFormat.format(date)}'),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async { final d = await _pickDate(date); if (d != null) refresh(() => date = d); },
          ),
          TextField(controller: notes, maxLines: 3,
              decoration: const InputDecoration(labelText: 'ملاحظات الصيانة')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final parsed = parseDecimal(amount.text);
            final value = parsed == null ? null : cleanAmount(parsed);
            final kmText = km.text.trim();
            final kmValue = kmText.isEmpty ? null : parseInteger(kmText);
            if (value == null || value <= 0 || (kmText.isNotEmpty && (kmValue == null || kmValue < 0))) {
              message('تحقق من التكلفة وقراءة العداد');
              return;
            }
            Navigator.pop(ctx, {
              'type': type, 'amount': value, 'km': kmValue,
              'date': date.toIso8601String(), 'notes': notes.text.trim(),
            });
          }, child: Text(old == null ? 'إضافة' : 'حفظ التعديل')),
        ],
      )),
    );

    if (result != null && mounted) {
      final enteredKm = result['km'] as int?;
      setState(() {
        if (editIndex == null) {
          maintenanceRecords.insert(0, result);
        } else if (editIndex >= 0 && editIndex < maintenanceRecords.length) {
          maintenanceRecords[editIndex] = result;
        }
        if (enteredKm != null && enteredKm > currentKm) {
  manualKm ??= currentKm;
  currentKm = enteredKm;
  _oilAlertPlayed = false;
}
        final d = DateTime.parse(result['date'] as String);
        selectedMonth = DateTime(d.year, d.month);
      });
      await saveData();
      _checkOilAlert();
      message(old == null ? 'تمت إضافة الصيانة' : 'تم تعديل الصيانة');
    }
    amount.dispose(); km.dispose(); notes.dispose();
  }

  Future<void> deleteRecord(_Record record) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل تريد حذف ${record.maintenance ? 'عملية الصيانة' : 'هذا المصروف'}؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (yes == true && mounted) {
      setState(() {
        if (record.maintenance) {
          maintenanceRecords.removeAt(record.index);
        } else {
          expenses.removeAt(record.index);
        }
      });
      await saveData();
      message('تم الحذف');
    }
  }

  Future<void> editRecord(_Record record) async {
    if (record.maintenance) {
      await addMaintenance(editIndex: record.index);
    } else {
      await addExpense(editIndex: record.index);
    }
  }

  Future<void> choosePhoto() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (picked == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final saved = await File(picked.path).copy(
        '${dir.path}/am_car_photo${DateTime.now().millisecondsSinceEpoch}.jpg');
      if (!mounted) return;
      setState(() => photoPath = saved.path);
      await saveData();
    } catch (e) {
      message('تعذر اختيار الصورة: $e');
    }
  }

  List<DateTime> get availableMonths {
    final map = <String, DateTime>{};
    final now = DateTime.now();
    map[monthKey(now)] = DateTime(now.year, now.month);
    for (final item in [...expenses, ...maintenanceRecords]) {
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      if (d != null) map[monthKey(d)] = DateTime(d.year, d.month);
    }
    final result = map.values.toList()..sort((a, b) => b.compareTo(a));
    return result;
  }

  Future<void> selectMonth() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      builder: (ctx) => SafeArea(child: ListView(shrinkWrap: true, children: [
        const ListTile(title: Text('اختر الشهر', style: TextStyle(fontWeight: FontWeight.bold))),
        ...availableMonths.map((m) => ListTile(
          leading: Icon(sameMonth(m, selectedMonth) ? Icons.radio_button_checked : Icons.radio_button_off),
          title: Text(monthLabel(m)),
          onTap: () => Navigator.pop(ctx, m),
        )),
      ])),
    );
    if (picked != null && mounted) setState(() => selectedMonth = picked);
  }

  Future<void> selectComparisonMonths() async {
    final choices = availableMonths;
    final selected = comparisonMonths.map(monthKey).toSet();
    final result = await showDialog<List<DateTime>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('اختيار أشهر المقارنة'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(shrinkWrap: true, children: choices.map((month) => CheckboxListTile(
            dense: true,
            value: selected.contains(monthKey(month)),
            title: Text(monthLabel(month)),
            onChanged: (value) => refresh(() {
              if (value == true) {
                selected.add(monthKey(month));
              } else {
                selected.remove(monthKey(month));
              }
            }),
          )).toList()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final picked = choices.where((m) => selected.contains(monthKey(m))).toList()
              ..sort((a, b) => a.compareTo(b));
            if (picked.length < 2) return;
            Navigator.pop(ctx, picked);
          }, child: const Text('اعتماد')),
        ],
      )),
    );
    if (result != null && mounted) setState(() => comparisonMonths = result);
  }

  Map<String, Map<String, double>> selectedMonthsComparison() {
    final months = comparisonMonths.isEmpty ? availableMonths.take(3).toList() : comparisonMonths;
    final result = <String, Map<String, double>>{};
    for (final month in months) {
      result[monthKey(month)] = {'expenses': 0, 'fuel': 0, 'maintenance': 0, 'total': 0};
    }
    for (final item in expenses) {
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      final key = d == null ? '' : monthKey(d);
      if (!result.containsKey(key)) continue;
      final amount = (item['amount'] as num?)?.toDouble() ?? 0;
      result[key]!['expenses'] = result[key]!['expenses']! + amount;
      if (['وقود السيارة', 'وقود'].contains('${item['category'] ?? ''}')) {
        result[key]!['fuel'] = result[key]!['fuel']! + amount;
      }
      result[key]!['total'] = result[key]!['total']! + amount;
    }
    for (final item in maintenanceRecords) {
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      final key = d == null ? '' : monthKey(d);
      if (!result.containsKey(key)) continue;
      final amount = (item['amount'] as num?)?.toDouble() ?? 0;
      result[key]!['maintenance'] = result[key]!['maintenance']! + amount;
      result[key]!['total'] = result[key]!['total']! + amount;
    }
    return result;
  }

  Future<Map<String, dynamic>> makeBackupData() async {
    String? photoBase64;
    if (photoPath.isNotEmpty) {
      final photo = File(photoPath);
      if (await photo.exists()) {
        photoBase64 = base64Encode(await photo.readAsBytes());
      }
    }
    return {
      'schemaVersion': 2,
      'currency': newCurrency ? 'new' : 'old',
      'createdAt': DateTime.now().toIso8601String(),
      'carType': carType,
      'plate': plate,
      'photoPath': photoPath,
      'photoBase64': photoBase64,
      'currentKm': currentKm,
      'nextOilKm': nextOilKm,
      'oilAlertMuted': oilAlertMuted,
      'expenses': expenses,
      'maintenanceRecords': maintenanceRecords,
      'recovery': [
        for (final k in prefs?.getKeys() ?? <String>{})
          if (k.startsWith('recovery_')) prefs!.getString(k),
      ],
    };
  }

  Future<void> backup() async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
  '${dir.path}/${generateFileName('AM_Backup', 'json')}',
);
      await file.writeAsString(jsonEncode(await makeBackupData()), flush: true);
      final result = await Share.shareXFiles([XFile(file.path)],
          text: 'نسخة احتياطية من A.M');
      if (result.status == ShareResultStatus.success) await _backupDone();
    } catch (e) {
      message('فشل إنشاء النسخة الاحتياطية: $e');
    }
  }

  Future<void> saveBackupToDevice() async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(await makeBackupData())));
      final savedUri = await FilePicker.platform.saveFile(
        dialogTitle: 'حفظ النسخة الاحتياطية',
        fileName: generateFileName('AM_Backup', 'json'),
        bytes: bytes,
      );
      if (savedUri == null) {
        message('تم إلغاء حفظ النسخة');
      } else {
        await _backupDone();
        message('تم حفظ النسخة الاحتياطية');
      }
    } catch (e) {
      message('تعذر حفظ النسخة على الجهاز: $e');
    }
  }
   String generateFileName(String prefix, [String? extension]) {
  final now = DateTime.now();
  final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
  final baseName = '${prefix}_$timestamp';

  return extension == null || extension.isEmpty
      ? baseName
      : '$baseName.$extension';
}
  
Future<void> restore() async {
  String? createdPhotoPath;
  bool rollbackFailed = false;

  try {
    final picked = await FilePicker.platform.pickFiles(
      withData: true,
    );

    if (picked == null || picked.files.isEmpty) return;

    final fileBytes = picked.files.single.bytes;
    if (fileBytes == null || fileBytes.isEmpty) {
      throw const FormatException('تعذر قراءة ملف النسخة الاحتياطية');
    }

    final decoded = jsonDecode(utf8.decode(fileBytes));
    if (decoded is! Map) {
      throw const FormatException('بنية النسخة غير صحيحة');
    }

    final data = Map<String, dynamic>.from(decoded);

    final versionValue = data['schemaVersion'];
    final version = versionValue == null
        ? 1
        : versionValue is num &&
                versionValue == versionValue.toInt()
            ? versionValue.toInt()
            : -1;

    if (version < 1 || version > 2) {
      throw const FormatException('إصدار النسخة غير مدعوم');
    }

    if (data['expenses'] is! List ||
    (version >= 2 && data['maintenanceRecords'] is! List) ||
    (data['maintenanceRecords'] != null &&
        data['maintenanceRecords'] is! List)) {
  throw const FormatException('النسخة ناقصة أو تالفة');
}

    if ((data['carType'] != null && data['carType'] is! String) ||
        (data['plate'] != null && data['plate'] is! String) ||
        (data['photoPath'] != null && data['photoPath'] is! String) ||
        (data['photoBase64'] != null && data['photoBase64'] is! String) ||
        (data['oilAlertMuted'] != null &&
            data['oilAlertMuted'] is! bool)) {
      throw const FormatException('بيانات السيارة غير صالحة');
    }

    final currentValue = data['currentKm'];
    final nextValue = data['nextOilKm'];

    if ((currentValue != null && currentValue is! num) ||
        (nextValue != null && nextValue is! num)) {
      throw const FormatException('قراءات العداد غير صالحة');
    }

    final restoredCurrentKm =
        currentValue == null ? 0 : (currentValue as num).toInt();
    final restoredNextOilKm =
        nextValue == null ? 5000 : (nextValue as num).toInt();

    if (restoredCurrentKm < 0 || restoredNextOilKm < 0) {
      throw const FormatException('قراءات العداد لا يمكن أن تكون سالبة');
    }

    final restoredExpenses = <Map<String, dynamic>>[];

    for (final item in data['expenses'] as List) {
      if (item is! Map) {
        throw const FormatException('يوجد سجل مصروف غير صالح');
      }

      final record = Map<String, dynamic>.from(item);
      final category = record['category'];
      final date = record['date'];
      final amount = record['amount'];
      final km = record['km'];
      final notes = record['notes'];

      if (category is! String ||
          category.trim().isEmpty ||
          date is! String ||
          DateTime.tryParse(date) == null ||
          amount is! num ||
          amount < 0 ||
          (km != null && (km is! num || km < 0)) ||
          (notes != null && notes is! String)) {
        throw const FormatException('بيانات أحد المصروفات غير صالحة');
      }

      for (final key in ['liters', 'literPrice']) {
        final value = record[key];
        if (value != null && (value is! num || value < 0)) {
          throw const FormatException('بيانات الوقود غير صالحة');
        }
      }

      if (category == 'وقود السيارة' &&
          (record['liters'] is! num ||
              (record['liters'] as num) <= 0 ||
              record['literPrice'] is! num ||
              (record['literPrice'] as num) <= 0)) {
        throw const FormatException('بيانات تعبئة الوقود ناقصة');
      }

      restoredExpenses.add(record);
    }

    final restoredMaintenance = <Map<String, dynamic>>[];

    for (final item in (data['maintenanceRecords'] as List? ?? [])) {
      if (item is! Map) {
        throw const FormatException('يوجد سجل صيانة غير صالح');
      }

      final record = Map<String, dynamic>.from(item);
      final type = record['type'];
      final date = record['date'];
      final amount = record['amount'];
      final km = record['km'];
      final notes = record['notes'];

      if (type is! String ||
          type.trim().isEmpty ||
          date is! String ||
          DateTime.tryParse(date) == null ||
          amount is! num ||
          amount < 0 ||
          (km != null && (km is! num || km < 0)) ||
          (notes != null && notes is! String)) {
        throw const FormatException('بيانات أحد سجلات الصيانة غير صالحة');
      }

      restoredMaintenance.add(record);
    }

    Uint8List? restoredPhotoBytes;
    final encodedPhoto = data['photoBase64'];

    if (encodedPhoto is String && encodedPhoto.isNotEmpty) {
      restoredPhotoBytes = Uint8List.fromList(
        base64Decode(encodedPhoto),
      );

      if (restoredPhotoBytes.isEmpty) {
        throw const FormatException('صورة السيارة في النسخة غير صالحة');
      }
    }

    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد استعادة النسخة'),
        content: const Text(
          'ستستبدل الاستعادة بيانات السيارة والمصاريف والصيانة الحالية بالبيانات الموجودة في النسخة الاحتياطية.\n\nهل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    String restoredPhotoPath = data['photoPath'] as String? ?? '';

    if (restoredPhotoBytes != null) {
      final dir = await getApplicationDocumentsDirectory();
      final restoredPhoto = File(
        '${dir.path}/am_car_photo_restored_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );

      await restoredPhoto.writeAsBytes(
        restoredPhotoBytes,
        flush: true,
      );

      createdPhotoPath = restoredPhoto.path;
      restoredPhotoPath = restoredPhoto.path;
    } else if (restoredPhotoPath.isNotEmpty &&
        !await File(restoredPhotoPath).exists()) {
      restoredPhotoPath = '';
    }

    prefs ??= await SharedPreferences.getInstance();
    final store = prefs!;

    final oldCarType = carType;
    final oldPlate = plate;
    final oldPhotoPath = photoPath;
    final oldCurrentKm = currentKm;
    final oldNextOilKm = nextOilKm;
    final oldOilAlertMuted = oilAlertMuted;
    final oldExpenses = jsonEncode(expenses);
    final oldMaintenance = jsonEncode(maintenanceRecords);

    try {
      if (!await store.setString(
          'carType', data['carType'] as String? ?? '')) {
        throw StateError('فشل حفظ نوع السيارة');
      }

      if (!await store.setString(
          'plate', data['plate'] as String? ?? '')) {
        throw StateError('فشل حفظ رقم اللوحة');
      }

      if (!await store.setString('photoPath', restoredPhotoPath) ||
          !await store.setInt('currentKm', restoredCurrentKm) ||
          !await store.setInt('nextOilKm', restoredNextOilKm) ||
          !await store.setBool(
            'oilAlertMuted',
            data['oilAlertMuted'] as bool? ?? false,
          ) ||
          !await store.setString(
            'expenses',
            jsonEncode(restoredExpenses),
          ) ||
          !await store.setString(
            'maintenanceRecords',
            jsonEncode(restoredMaintenance),
          )) {
        throw StateError('تعذر حفظ جميع بيانات النسخة');
      }
    } catch (saveError) {
      try {
        final results = await Future.wait<bool>([
          store.setString('carType', oldCarType),
          store.setString('plate', oldPlate),
          store.setString('photoPath', oldPhotoPath),
          store.setInt('currentKm', oldCurrentKm),
          store.setInt('nextOilKm', oldNextOilKm),
          store.setBool('oilAlertMuted', oldOilAlertMuted),
          store.setString('expenses', oldExpenses),
          store.setString('maintenanceRecords', oldMaintenance),
        ]);

        if (results.any((result) => !result)) {
          rollbackFailed = true;
        }
      } catch (_) {
        rollbackFailed = true;
      }

      throw StateError('فشل حفظ النسخة: $saveError');
    }

    setState(() {
      carType = data['carType'] as String? ?? '';
      plate = data['plate'] as String? ?? '';
      photoPath = restoredPhotoPath;
      currentKm = restoredCurrentKm;
      nextOilKm = restoredNextOilKm;
      oilAlertMuted = data['oilAlertMuted'] as bool? ?? false;
      expenses = restoredExpenses;
      maintenanceRecords = restoredMaintenance;

      final now = DateTime.now();
      selectedMonth = DateTime(now.year, now.month);
      _oilAlertPlayed = false;
    });

    createdPhotoPath = null;
    manualKm = null;
    await store.remove('manualKm');
    _savedKms = recordKms([...expenses, ...maintenanceRecords]);
    final currency = data['currency'];
    if (currency == 'new' || currency == 'old') {
      await store.setString('currency', currency as String);
      if (mounted) setState(() => newCurrency = currency == 'new');
    }
    _checkOilAlert();
    message('تمت الاستعادة بنجاح');
  } catch (e) {
    if (createdPhotoPath != null) {
      try {
        final photo = File(createdPhotoPath);
        if (await photo.exists()) {
          await photo.delete();
        }
      } catch (_) {}
    }

    if (rollbackFailed) {
      message(
        'تعذرت الاستعادة ولم يكتمل التراجع عن بعض عمليات الحفظ. احتفظ بنسختك الاحتياطية ولا تغلق التطبيق.',
      );
    } else {
      message('تعذرت استعادة النسخة، وتم الحفاظ على البيانات الحالية: $e');
    }
  }
}

CellValue? _numberCell(Object? value) {
  if (value is int) return IntCellValue(value);
  if (value is double) return DoubleCellValue(value);
  return null;
}

Future<void> exportExcel() async {
  try {
    final book = Excel.createExcel();

    final expenseSheet = book['المصاريف'];
    book.setDefaultSheet('المصاريف');
    book.delete('Sheet1');
    expenseSheet.appendRow([
      TextCellValue('التاريخ'),
      TextCellValue('الفئة'),
      TextCellValue('المبلغ ($currencyShort)'),
      TextCellValue('كمية الوقود ليتر'),
      TextCellValue('سعر الليتر ($currencyShort)'),
      TextCellValue('قراءة العداد'),
      TextCellValue('الملاحظات'),
    ]);

    for (final e in expenses) {
      final d = DateTime.tryParse('${e['date'] ?? ''}');
      expenseSheet.appendRow([
        TextCellValue(d == null ? '' : dateFormat.format(d)),
        TextCellValue('${e['category'] ?? ''}'),
        _numberCell(e['amount']),
        _numberCell(e['liters']),
        _numberCell(e['literPrice']),
        _numberCell(e['km']),
        TextCellValue('${e['notes'] ?? ''}'),
      ]);
    }

    final maintenanceSheet = book['الصيانة'];
    maintenanceSheet.appendRow([
      TextCellValue('التاريخ'),
      TextCellValue('نوع الصيانة'),
      TextCellValue('التكلفة ($currencyShort)'),
      TextCellValue('قراءة العداد'),
      TextCellValue('الملاحظات'),
    ]);

    for (final e in maintenanceRecords) {
      final d = DateTime.tryParse('${e['date'] ?? ''}');
      maintenanceSheet.appendRow([
        TextCellValue(d == null ? '' : dateFormat.format(d)),
        TextCellValue('${e['type'] ?? ''}'),
        _numberCell(e['amount']),
        _numberCell(e['km']),
        TextCellValue('${e['notes'] ?? ''}'),
      ]);
    }

    final encoded = book.encode();

    if (encoded == null || encoded.length < 4) {
      throw Exception('تعذر إنشاء ملف Excel صالح');
    }

    final excelBytes = Uint8List.fromList(encoded);

    if (excelBytes[0] != 0x50 || excelBytes[1] != 0x4B) {
      throw const FormatException('صيغة ملف Excel الناتج غير صحيحة');
    }

    if (!mounted) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            const ListTile(
              title: Text('تصدير تقرير Excel'),
            ),
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('حفظ الملف على الجهاز'),
              onTap: () => Navigator.pop(ctx, 'save'),
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('مشاركة الملف'),
              onTap: () => Navigator.pop(ctx, 'share'),
            ),
          ],
        ),
      ),
    );

    if (action == 'save') {
      final savedUri = await FileSaver.instance.saveAs(
        name: generateFileName('AM_Expenses'),
        bytes: excelBytes,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );

      if (savedUri == null || savedUri.isEmpty) {
        message('تم إلغاء حفظ تقرير Excel');
      } else {
        message('تم حفظ تقرير Excel بنجاح');
      }
    } else if (action == 'share') {
      final dir = await getTemporaryDirectory();
      final file = File(
  '${dir.path}/${generateFileName('AM_Expenses', 'xlsx')}',
);

      await file.writeAsBytes(excelBytes, flush: true);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'تقرير المصاريف والصيانة من A.M',
      );
    }
  } catch (e) {
    message('فشل تصدير Excel: $e');
  }
}



  Widget _summaryCard(String title, String value, IconData icon, {Color? color}) {
    color ??= amColor;
    return Expanded(child: Card(child: Padding(
      padding: const EdgeInsets.all(13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 23),
        const SizedBox(height: 9),
        Text(title, style: TextStyle(fontSize: 14, color: mutedColor)),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: color))),
      ]),
    )));
  }

  Widget _recordTile(_Record r) {
    final amount = money.format(r.amount);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: r.maintenance ? pale(const Color(0xFFFFF1DF)) : amPale,
          child: Icon(r.maintenance ? Icons.build : Icons.receipt_long,
            color: r.maintenance ? Colors.deepOrange : amColor),
        ),
        title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${r.maintenance ? 'صيانة' : 'مصروف'} • ${dateFormat.format(r.date)}'
            '${r.notes.isEmpty ? '' : '\n${r.notes}'}'),
        isThreeLine: r.notes.isNotEmpty,
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'edit') editRecord(r);
            if (v == 'delete') deleteRecord(r);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('تعديل')),
            PopupMenuItem(value: 'delete', child: Text('حذف')),
          ],
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$amount ل.س', style: TextStyle(fontWeight: FontWeight.bold, color: amColor, fontSize: 12)),
            const Icon(Icons.more_vert, size: 18),
          ]),
        ),
      ),
    );
  }

  Future<void> deleteExpensesForMonth(DateTime month) async {
    final count = expenses.where((e) {
      final d = DateTime.tryParse('${e['date'] ?? ''}');
      return d != null && sameMonth(d, month);
    }).length;
    if (count == 0) { message('لا توجد مصاريف في الشهر المحدد'); return; }
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد حذف مصاريف الشهر'),
        content: Text('سيتم حذف $count مصروفاً من ${monthLabel(month)} فقط. لن تتأثر سجلات الصيانة أو مصاريف الأشهر الأخرى.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف المصاريف')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => expenses.removeWhere((e) {
      final d = DateTime.tryParse('${e['date'] ?? ''}');
      return d != null && sameMonth(d, month);
    }));
    await saveData();
    message('تم حذف مصاريف الشهر المحدد');
  }

  Future<void> deleteAllMaintenance() async {
    if (maintenanceRecords.isEmpty) { message('لا توجد سجلات صيانة'); return; }
    final count = maintenanceRecords.length;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد حذف سجلات الصيانة'),
        content: Text('سيتم حذف جميع سجلات الصيانة وعددها $count فقط. لن تتأثر المصاريف.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف الصيانة')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => maintenanceRecords.clear());
    await saveData();
    message('تم حذف سجلات الصيانة فقط');
  }
 Future<void> deleteSelectedCategory(
    DateTime month, String type, String group) async {
  if (type == 'الكل' || group == 'الكل') {
    message('اختر نوع العملية والفئة أولاً');
    return;
  }

  final isMaintenance = type == 'صيانة';
  final source = isMaintenance ? maintenanceRecords : expenses;
  final key = isMaintenance ? 'type' : 'category';

  final count = source.where((item) {
    final d = DateTime.tryParse('${item['date'] ?? ''}');
    return d != null &&
        sameMonth(d, month) &&
        '${item[key] ?? ''}' == group;
  }).length;

  if (count == 0) {
    message('لا توجد سجلات لهذه الفئة في الشهر المحدد');
    return;
  }

  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تأكيد حذف الفئة'),
      content: Text(
        'سيتم حذف $count ${isMaintenance ? 'سجل صيانة' : 'مصروف'} '
        'من فئة "$group" في ${monthLabel(month)} فقط. '
        'لن تتأثر الفئات الأخرى أو سجلات القسم الآخر. هل تريد المتابعة؟',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('حذف'),
        ),
      ],
    ),
  );

  if (yes != true || !mounted) return;

  setState(() {
    source.removeWhere((item) {
      final d = DateTime.tryParse('${item['date'] ?? ''}');
      return d != null &&
          sameMonth(d, month) &&
          '${item[key] ?? ''}' == group;
    });
  });

  await saveData();
  message('تم حذف سجلات فئة "$group" فقط');
} 

  Future<void> openUnifiedRegister() async {
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => UnifiedRegisterPage(
        expenses: expenses,
        maintenanceRecords: maintenanceRecords,
        availableMonths: availableMonths,
        initialMonth: selectedMonth,
        money: money,
        dateFormat: dateFormat,
        onEditExpense: (i) => addExpense(editIndex: i),
        onEditMaintenance: (i) => addMaintenance(editIndex: i),
        onDeleteExpense: (i) async {
          if (i >= 0 && i < expenses.length) {
            final item = expenses[i];
            final d = DateTime.tryParse('${item['date'] ?? ''}') ?? DateTime.now();
            await deleteRecord(_Record(maintenance: false, index: i, data: item, date: d));
          }
        },
        onDeleteMaintenance: (i) async {
          if (i >= 0 && i < maintenanceRecords.length) {
            final item = maintenanceRecords[i];
            final d = DateTime.tryParse('${item['date'] ?? ''}') ?? DateTime.now();
            await deleteRecord(_Record(maintenance: true, index: i, data: item, date: d));
          }
        },
        onDeleteSelectedCategory: deleteSelectedCategory,
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final remaining = nextOilKm - currentKm;
    final oilDue = remaining <= 500;
    final recent = allRecordsSorted.take(3).toList();
    final compare = selectedMonthsComparison();
    final maxAmount = compare.values.map((v) => v['total'] ?? 0).fold<double>(0, (a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
         Listener(
  onPointerDown: (_) => _showLogoPreview(),
  onPointerUp: (_) => _hideLogoPreview(),
  onPointerCancel: (_) => _hideLogoPreview(),
  child: ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Transform.scale(
      scale: 1.35,
      child: Image.asset(
        logoAsset,
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.directions_car, size: 36),
      ),
    ),
  ),
),
          const Text('A.M', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
        ]),
        actions: [
         
PopupMenuButton<String>(
  tooltip: 'القائمة',
  onSelected: (v) {
    if (v == 'license') showSubscription();
    if (v == 'settings') showSettings();
    if (v == 'excel') exportExcel();
    if (v == 'backup') backup();
    if (v == 'saveBackup') saveBackupToDevice();
    if (v == 'restore') restore();
    if (v == 'sound') chooseOilAlertSound();
    if (v == 'testSound') testOilAlertSound();
    if (v == 'stopSound') stopOilAlertSound();
if (v == 'removeSound') removeOilAlertSound();
if (v == 'guide') showUsageGuide();
  },
  itemBuilder: (_) => const [
    PopupMenuItem(value: 'license', child: Text('الاشتراك')),
    PopupMenuItem(value: 'settings', child: Text('الإعدادات')),
    PopupMenuItem(value: 'excel', child: Text('تصدير Excel')),
    PopupMenuItem(value: 'backup', child: Text('نسخة احتياطية ومشاركة')),
    PopupMenuItem(value: 'saveBackup', child: Text('حفظ نسخة احتياطية على الجهاز')),
    PopupMenuItem(value: 'restore', child: Text('استعادة نسخة')),
    PopupMenuDivider(),
    PopupMenuItem(value: 'sound', child: Text('اختيار صوت تنبيه الزيت')),
    PopupMenuItem(value: 'testSound', child: Text('تجربة صوت التنبيه')),
        PopupMenuItem(value: 'stopSound', child: Text('إيقاف صوت التنبيه')),
    PopupMenuItem(value: 'removeSound', child: Text('حذف الصوت المختار')),
    PopupMenuDivider(),
    PopupMenuItem(value: 'guide', child: Text('دليل المستخدم')),
  ],
),
          
         ],
             ), 
    body: NestedScrollView(
  headerSliverBuilder: (context, innerBoxIsScrolled) => [  
    SliverPersistentHeader(
  pinned: true,
  delegate: _CarHeaderDelegate(
    builder: (context, progress) {
      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: SizedBox.expand(
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                onTap: choosePhoto,
                child: photoPath.isNotEmpty &&
                        File(photoPath).existsSync()
                    ? Image.file(
                        File(photoPath),
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: amPale,
                        child: Center(
                          child: Icon(
                            Icons.add_a_photo,
                            size: 42,
                            color: amColor,
                          ),
                        ),
                      ),
              ),
              IgnorePointer(
  child: Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Color(0xDD000000),
        ],
      ),
    ),
  ),
),
              Positioned(
                right: 16,
                left: 60,
                bottom: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      carType.isEmpty ? 'أضف نوع السيارة' : carType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17 - (2 * progress),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      plate.isEmpty ? 'أضف رقم اللوحة' : plate,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13 - progress,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 4,
                bottom: 0,
                child: IconButton(
                  onPressed: editCar,
                  icon: const Icon(
                    Icons.edit,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  ),
),
      ],
  body: ListView(
              
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
    children: [
        if (loadError != null)
          Card(child: Padding(padding: const EdgeInsets.all(10),
            child: Text(loadError!, style: const TextStyle(color: Colors.red)))),
        
        if (backupOverdue)
          Card(
            color: pale(const Color(0xFFE8F1FA)),
            child: ListTile(
              leading: const Icon(Icons.backup),
              title: const Text('مر أسبوع دون نسخة احتياطية'),
              subtitle: const Text('اضغط لحفظ نسخة على الهاتف'),
              onTap: saveBackupToDevice,
            ),
          ),
        if (license != null && (!license!.subscribed || license!.daysLeft <= 30))
          Card(
            color: license!.active ? pale(const Color(0xFFFFF4E0)) : pale(const Color(0xFFFFEBEE)),
            child: ListTile(
              leading: const Icon(Icons.key),
              title: Text(!license!.subscribed
                  ? 'نسخة تجريبية: متبقي ${license!.trialLeft} قيد'
                  : license!.active
                      ? 'متبقي ${license!.daysLeft} يوم'
                      : 'انتهى الاشتراك'),
              subtitle: const Text('اضغط لإدخال رمز الاشتراك'),
              onTap: showSubscription,
            ),
          ),
        const SizedBox(height: 8),
        Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.speed, color: amColor),
              const SizedBox(width: 8),
              const Expanded(child: Text('عداد السيارة وتغيير الزيت',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17))),
              TextButton(onPressed: editOdometer, child: const Text('تعديل')),
            ]),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _odometerValue('العداد الحالي', money.format(currentKm)),
              _odometerValue('موعد الزيت القادم', money.format(nextOilKm)),
            ]),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: oilDue ? pale(const Color(0xFFFFEBEE)) : pale(const Color(0xFFEAF5EC)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(children: [
                Text(
                  remaining < 0
                      ? 'تجاوزت موعد تغيير الزيت بـ ${money.format(remaining.abs())} كم'
                      : remaining == 0
                          ? 'حان موعد تغيير الزيت الآن'
                          : 'المتبقي ${money.format(remaining)} كم لتغيير الزيت',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold,
                    color: oilDue ? Colors.red : Colors.green.shade800),
                ),
                   if (oilDue)
  TextButton.icon(
    onPressed: silenceOilAlert,
    icon: const Icon(Icons.volume_off),
    label: const Text('إيقاف الصوت'),
  ),
 
              ]),
            ),
          ],
        ))),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text('ملخص الشهر ($currencyShort)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          TextButton.icon(onPressed: selectMonth, icon: const Icon(Icons.calendar_month),
            label: Text(monthLabel(selectedMonth))),
        ]),
        Row(children: [
          _summaryCard('المصاريف', '${money.format(total)}', Icons.receipt_long),
          const SizedBox(width: 7),
          _summaryCard('الوقود', '${money.format(fuelTotal)}', Icons.local_gas_station, color: Colors.deepOrange),
        ]),
        Row(children: [
          _summaryCard('الصيانة', '${money.format(monthlyMaintenanceTotal)}', Icons.build),
          const SizedBox(width: 7),
          _summaryCard('الإجمالي', '${money.format(monthlyGrandTotal)}', Icons.account_balance_wallet, color: Colors.green.shade700),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: FilledButton.icon(
            onPressed: addExpense, icon: const Icon(Icons.add),
            label: const Text('إضافة مصروف'),
          )),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(
            onPressed: addMaintenance, icon: const Icon(Icons.build),
            label: const Text('إضافة صيانة'),
          )),
        ]),
        const SizedBox(height: 16),
        const Text('آخر العمليات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(18),
            child: Center(child: Text('لا توجد عمليات مسجلة حتى الآن'))))
        else
          ...recent.map(_recordTile),
        OutlinedButton.icon(
          onPressed: openUnifiedRegister,
          icon: const Icon(Icons.list_alt),
          label: const Text('عرض جميع المصاريف والصيانة'),
        ),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: Text('مقارنة الأشهر',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
              TextButton.icon(
                onPressed: selectComparisonMonths,
                icon: const Icon(Icons.tune),
                label: const Text('اختيار الأشهر'),
              ),
            ]),
            const SizedBox(height: 14),
            if (compare.isEmpty)
              const Text('لا توجد أشهر كافية للمقارنة')
            else ...[
              TextButton.icon(
                onPressed: editTankFull,
                icon: const Icon(Icons.local_gas_station, size: 18),
                label: Text('الخزان الممتلئ = ${money.format(tankCapacity(maxAmount, newCurrency ? tankFull : tankFull * oldPerNew))} (تغيير)'),
              ),
              SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: compare.entries.map((entry) {
                  
                  final values = entry.value;
                  final totalAmount = values['total'] ?? 0;
                  return SizedBox(width: 112, child: Column(children: [
                    Text(money.format(totalAmount), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    FuelTank(
                      level: tankLevel(totalAmount, maxAmount,
                          newCurrency ? tankFull : tankFull * oldPerNew),
                      outline: amColor,
                      parts: [
                        ((values['expenses'] ?? 0) - (values['fuel'] ?? 0), amColor),
                        (values['fuel'] ?? 0, Colors.deepOrange),
                        (values['maintenance'] ?? 0, Colors.green),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(monthLabel(DateTime.parse('${entry.key}-01')),
    style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 7),
                    Text('مصروف ${money.format(values['expenses'] ?? 0)}', style: TextStyle(fontSize: 12, color: amColor)),
                    Text('وقود ${money.format(values['fuel'] ?? 0)}', style: const TextStyle(fontSize: 12, color: Colors.deepOrange)),
                    Text('صيانة ${money.format(values['maintenance'] ?? 0)}', style: const TextStyle(fontSize: 12, color: Colors.green)),
                  ]));
                }).toList(),
              )),
              const SizedBox(height: 4),
              Text('الإجمالي والمصاريف والوقود والصيانة لكل شهر • اختر شهرين أو أكثر',
                style: TextStyle(fontSize: 13, color: mutedColor)),
            ],
          ],
        ))),
            ]),
    ),
    bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        selectedItemColor: amColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        onTap: (i) {
          if (i == 1) openUnifiedRegister();
          if (i == 2) editCar();
          if (i == 3) {
            showModalBottomSheet<void>(context: context, builder: (ctx) => SafeArea(
              child: Wrap(children: [
                ListTile(leading: const Icon(Icons.key), title: const Text('الاشتراك'),
                  onTap: () { Navigator.pop(ctx); showSubscription(); }),
                ListTile(leading: const Icon(Icons.settings), title: const Text('الإعدادات'),
                  onTap: () { Navigator.pop(ctx); showSettings(); }),
                ListTile(leading: const Icon(Icons.file_download), title: const Text('تصدير Excel'),
                  onTap: () { Navigator.pop(ctx); exportExcel(); }),
                ListTile(leading: const Icon(Icons.backup), title: const Text('نسخة احتياطية ومشاركة'),
                  onTap: () { Navigator.pop(ctx); backup(); }),
                ListTile(leading: const Icon(Icons.save_alt), title: const Text('حفظ نسخة احتياطية على الجهاز'),
                  onTap: () { Navigator.pop(ctx); saveBackupToDevice(); }),
                ListTile(leading: const Icon(Icons.restore), title: const Text('استعادة نسخة'),
                  onTap: () { Navigator.pop(ctx); restore(); }),
              ]),
            ));
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt_long), label: 'السجل'),
          BottomNavigationBarItem(icon: Icon(Icons.directions_car), label: 'السيارة'),
          BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'المزيد'),
        ],
      ),
    );
  }
@override
void dispose() {
  WidgetsBinding.instance.removeObserver(this);
  _hideLogoPreview();
  unawaited(_oilAudioPlayer.dispose());
  super.dispose();
}
  Widget _odometerValue(String label, String value) => Column(children: [
    Text(label, style: TextStyle(color: mutedColor, fontSize: 12)),
    const SizedBox(height: 4),
    Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: amColor)),
  ]);
}

class _CarHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget Function(BuildContext, double) builder;

  _CarHeaderDelegate({required this.builder});

  @override
  double get minExtent => 88;

  @override
  double get maxExtent => 190;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final progress =
        (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);

    return builder(context, progress);
  }

  @override
  bool shouldRebuild(covariant _CarHeaderDelegate oldDelegate) {
    return oldDelegate.builder != builder;
  }
}
   

  
      
class UnifiedRegisterPage extends StatefulWidget {
  final List<Map<String, dynamic>> expenses;
  final List<Map<String, dynamic>> maintenanceRecords;
  final List<DateTime> availableMonths;
  final DateTime initialMonth;
  final NumberFormat money;
  final DateFormat dateFormat;
  final Future<void> Function(int) onEditExpense;
  final Future<void> Function(int) onEditMaintenance;
  final Future<void> Function(int) onDeleteExpense;
  final Future<void> Function(int) onDeleteMaintenance;
  final Future<void> Function(DateTime, String, String)
      onDeleteSelectedCategory;

  const UnifiedRegisterPage({
    super.key,
    required this.expenses,
    required this.maintenanceRecords,
    required this.availableMonths,
    required this.initialMonth,
    required this.money,
    required this.dateFormat,
    required this.onEditExpense,
    required this.onEditMaintenance,
    required this.onDeleteExpense,
    required this.onDeleteMaintenance,
    required this.onDeleteSelectedCategory,
  });

  @override
  State<UnifiedRegisterPage> createState() =>
      _UnifiedRegisterPageState();
}

class _UnifiedRegisterPageState
    extends State<UnifiedRegisterPage> {
  late DateTime selectedMonth;
  String selectedType = 'الكل';
  String selectedGroup = 'الكل';
  String query = '';
  bool selectAll = false;

  final TextEditingController searchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    selectedMonth = widget.initialMonth;
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  String monthLabel(DateTime d) {
    const months = [
      'كانون الثاني',
      'شباط',
      'آذار',
      'نيسان',
      'أيار',
      'حزيران',
      'تموز',
      'آب',
      'أيلول',
      'تشرين الأول',
      'تشرين الثاني',
      'كانون الأول',
    ];

    return '${months[d.month - 1]} ${d.year}';
  }
   List<DateTime> get currentAvailableMonths {
    final months = <String, DateTime>{};
    final now = DateTime.now();

    months['${now.year}-${now.month}'] =
        DateTime(now.year, now.month);

    for (final item in [
      ...widget.expenses,
      ...widget.maintenanceRecords,
    ]) {
      final date = DateTime.tryParse('${item['date'] ?? ''}');

      if (date != null) {
        months['${date.year}-${date.month}'] =
            DateTime(date.year, date.month);
      }
    }

    return months.values.toList()
      ..sort((a, b) => b.compareTo(a));
  } 

  bool sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  List<_Record> get allRecords {
    final list = <_Record>[];

    for (var i = 0; i < widget.expenses.length; i++) {
      final e = widget.expenses[i];
      final d = DateTime.tryParse('${e['date'] ?? ''}');

      if (d != null) {
        list.add(_Record(
          maintenance: false,
          index: i,
          data: e,
          date: d,
        ));
      }
    }

    for (var i = 0;
        i < widget.maintenanceRecords.length;
        i++) {
      final e = widget.maintenanceRecords[i];
      final d = DateTime.tryParse('${e['date'] ?? ''}');

      if (d != null) {
        list.add(_Record(
          maintenance: true,
          index: i,
          data: e,
          date: d,
        ));
      }
    }

    return list;
  }

  List<_Record> get filtered {
    final q = query.trim().toLowerCase();

    return allRecords.where((r) {
      if (!sameMonth(r.date, selectedMonth)) {
        return false;
      }

      if (selectedType == 'مصروف' && r.maintenance) {
        return false;
      }

      if (selectedType == 'صيانة' && !r.maintenance) {
        return false;
      }

      if (selectedGroup != 'الكل' &&
          r.title != selectedGroup) {
        return false;
      }

      if (q.isNotEmpty) {
        final haystack =
            '${r.title} ${r.notes} ${cleanAmount(r.amount)} '
            '${r.data['km'] ?? ''} ${r.date}'.toLowerCase();

        if (!haystack.contains(q)) {
          return false;
        }
      }

      return true;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Widget build(BuildContext context) {
    final records = filtered;

    final groups = <String>{
      'الكل',
      if (selectedType == 'مصروف' ||
          selectedType == 'الكل')
        ...widget.expenses
            .map((e) => '${e['category'] ?? ''}')
            .where((e) => e.isNotEmpty),
      if (selectedType == 'صيانة' ||
          selectedType == 'الكل')
        ...widget.maintenanceRecords
            .map((e) => '${e['type'] ?? ''}')
            .where((e) => e.isNotEmpty),
    }.toList();

    final sum = records.fold<double>(
      0,
      (s, r) => s + r.amount,
    );
    final monthlyFuelRecords = widget.expenses.where((e) {
      final d = DateTime.tryParse('${e['date'] ?? ''}');
      return d != null && sameMonth(d, selectedMonth) &&
          '${e['category'] ?? ''}' == 'وقود السيارة';
    }).toList();
    final monthlyFuelLiters = monthlyFuelRecords.fold<double>(
      0, (total, e) => total + ((e['liters'] as num?)?.toDouble() ?? 0),
    );
    final monthlyFuelAmount = monthlyFuelRecords.fold<double>(
      0.0, (total, e) => total + ((e['amount'] as num?)?.toDouble() ?? 0),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('مصاريف وصيانة'),
      ),
      body: Column(
        children: [
  DropdownButtonFormField<DateTime>(
    value: currentAvailableMonths.any(
  (m) => sameMonth(m, selectedMonth),
)
    ? currentAvailableMonths.firstWhere(
        (m) => sameMonth(m, selectedMonth),
      )
    : selectedMonth,
decoration: const InputDecoration(
  labelText: 'الشهر',
  prefixIcon: Icon(Icons.calendar_month),
),
items: currentAvailableMonths
    .map((m) => DropdownMenuItem(
          value: m,
          child: Text(monthLabel(m)),
        ))
    .toList(),
onChanged: (v) {
  if (v != null) {
    setState(() {
      selectedMonth = v;
      selectAll = false;
    });
  }
},
),
    
          
         

                const SizedBox(height: 9),

                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedType,
                        decoration: const InputDecoration(
                          labelText: 'نوع العملية',
                        ),
                        items: const [
                          'الكل',
                          'مصروف',
                          'صيانة',
                        ]
                            .map((v) => DropdownMenuItem(
                                  value: v,
                                  child: Text(v),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              selectedType = v;
                              selectedGroup = 'الكل';
                              selectAll = false;
                            });
                          }
                        },
                      ),
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: groups.contains(selectedGroup)
                            ? selectedGroup
                            : 'الكل',
                        decoration: const InputDecoration(
                          labelText: 'الفئة / المجموعة',
                        ),
                        items: groups
                            .map((v) => DropdownMenuItem(
                                  value: v,
                                  child: Text(
                                    v,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              selectedGroup = v;
                              selectAll = false;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 9),

                TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    labelText:
                        'بحث بالاسم أو المبلغ أو الملاحظات أو العداد',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              searchController.clear();
                              setState(() => query = '');
                            },
                          ),
                  ),
                  onChanged: (v) {
                    setState(() => query = v);
                  },
                ),

                const SizedBox(height: 9),

                Card(
                  color: amPale,
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'إجمالي النتائج',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text('${records.length} عملية'),
                          ],
                        ),
                        Text(
                          '${widget.money.format(sum)} ل.س',
                          style: TextStyle(
                            color: amColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (selectedType != 'صيانة' &&
                    (selectedGroup == 'الكل' || selectedGroup == 'وقود السيارة') &&
                    monthlyFuelRecords.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('ملخص الوقود - ${monthLabel(selectedMonth)}',
                              style: TextStyle(fontWeight: FontWeight.bold, color: amColor)),
                          const SizedBox(height: 6),
                          Text('إجمالي الليترات: ${monthlyFuelLiters.toStringAsFixed(2)} ليتر'),
                          Text('إجمالي المدفوع: ${widget.money.format(monthlyFuelAmount)} ل.س'),
                          Text('عدد مرات التعبئة: ${monthlyFuelRecords.length}'),
                        ],
                      ),
                    ),
                  ),

                if ((selectedType == 'مصروف' ||
                        selectedType == 'صيانة') &&
                    selectedGroup != 'الكل') ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: selectAll,
                    title: Text(
                      'تحديد جميع عمليات "$selectedGroup" '
                      'في ${monthLabel(selectedMonth)}',
                    ),
                    subtitle: const Text(
                      'سيقتصر الحذف على هذه الفئة والنوع المحددين فقط',
                    ),
                    onChanged: (value) {
                      setState(() {
                        selectAll = value ?? false;
                      });
                    },
                  ),

                  if (selectAll)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                        ),
                        onPressed: () async {
                          await widget.onDeleteSelectedCategory(
                            selectedMonth,
                            selectedType,
                            selectedGroup,
                          );

                          if (mounted) {
                            setState(() {
                              selectAll = false;
                            });
                          }
                        },
                        icon: const Icon(Icons.delete_sweep),
                        label: Text(
                          'حذف سجلات "$selectedGroup" فقط',
                        ),
                      ),
                    ),
                ],
             

          Expanded(
            child: records.isEmpty
                ? const Center(
                    child: Text('لا توجد عمليات مطابقة'),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      12, 0, 12, 16,
                    ),
                    itemCount: records.length,
                    itemBuilder: (ctx, i) {
                      final r = records[i];

                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: r.maintenance
                                ? pale(const Color(0xFFFFF1DF))
                                : amPale,
                            child: Icon(
                              r.maintenance
                                  ? Icons.build
                                  : Icons.receipt_long,
                              color: r.maintenance
                                  ? Colors.deepOrange
                                  : amColor,
                            ),
                          ),
                          title: Text(
                            r.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${r.maintenance ? 'صيانة' : 'مصروف'}'
                            ' • ${widget.dateFormat.format(r.date)}'
                            ' • العداد: ${r.data['km'] ?? '-'} كم'
                            '${!r.maintenance && r.title == 'وقود السيارة' && r.data['liters'] != null ? '\nالكمية: ${((r.data['liters'] as num).toDouble()).toStringAsFixed(2)} ليتر • سعر الليتر: ${widget.money.format((r.data['literPrice'] as num?)?.toDouble() ?? 0)} ل.س' : ''}'
                            '${r.notes.isEmpty ? '' : '\n${r.notes}'}',
                          ),
                          isThreeLine: true,
                          trailing: SizedBox(
                            width: 105,
                            child: Column(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                FittedBox(
                                  child: Text(
                                    '${widget.money.format(r.amount)} ل.س',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: amColor,
                                    ),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  padding: EdgeInsets.zero,
                                  onSelected: (v) async {
                                    if (r.maintenance) {
                                      if (v == 'edit') {
                                        await widget
                                            .onEditMaintenance(r.index);
                                      }
                                      if (v == 'delete') {
                                        await widget
                                            .onDeleteMaintenance(r.index);
                                      }
                                    } else {
                                      if (v == 'edit') {
                                        await widget
                                            .onEditExpense(r.index);
                                      }
                                      if (v == 'delete') {
                                        await widget
                                            .onDeleteExpense(r.index);
                                      }
                                    }

                                     if (mounted) {
                                     final months = currentAvailableMonths;
                                     if (!months.any((m) => sameMonth(m, selectedMonth))) {
                                      selectedMonth = months.first;
  }
  setState(() {});
}
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('تعديل'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('حذف'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}




