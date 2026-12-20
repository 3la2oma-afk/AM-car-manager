import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Color amColor = Color(0xFF167D70);
const String logoAsset = 'file_00000000d82481f4a99ea1e7ba3d8ad2.png';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AMApp());
}

class AMApp extends StatelessWidget {
  const AMApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'A.M Car Manager',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: amColor),
        scaffoldBackgroundColor: const Color(0xFFF4F6F7),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: amColor,
          elevation: 1,
          centerTitle: false,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomePage(),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  SharedPreferences? prefs;
  bool loading = true;
  String? loadError;

  String carType = '';
  String plate = '';
  String photoPath = '';
  int currentKm = 0;
  int nextOilKm = 5000;
  List<Map<String, dynamic>> expenses = [];

  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  final NumberFormat money = NumberFormat('#,##0', 'en_US');
  final DateFormat dateFormat = DateFormat('yyyy-MM-dd');

  String monthKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

  String monthLabel(DateTime d) {
    const months = [
      'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
      'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول'
    ];
    return '${months[d.month - 1]} ${d.year}';
  }

  bool sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  List<Map<String, dynamic>> get filteredExpenses => expenses.where((e) {
        final d = DateTime.tryParse('${e['date'] ?? ''}');
        return d != null && sameMonth(d, selectedMonth);
      }).toList();

  int get total => filteredExpenses.fold<int>(
        0, (s, e) => s + ((e['amount'] as num?)?.toInt() ?? 0));

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    try {
      prefs = await SharedPreferences.getInstance();
      carType = prefs!.getString('carType') ?? '';
      plate = prefs!.getString('plate') ?? '';
      photoPath = prefs!.getString('photoPath') ?? '';
      currentKm = prefs!.getInt('currentKm') ?? 0;
      nextOilKm = prefs!.getInt('nextOilKm') ?? 5000;
      final raw = prefs!.getString('expenses');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          expenses = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (e) {
      loadError = 'تعذر قراءة بعض البيانات: $e';
    }
    if (!mounted) return;
    setState(() {
      selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
      loading = false;
    });
  }

  Future<void> saveData() async {
    prefs ??= await SharedPreferences.getInstance();
    await prefs!.setString('carType', carType);
    await prefs!.setString('plate', plate);
    await prefs!.setString('photoPath', photoPath);
    await prefs!.setInt('currentKm', currentKm);
    await prefs!.setInt('nextOilKm', nextOilKm);
    await prefs!.setString('expenses', jsonEncode(expenses));
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> editCar() async {
    final type = TextEditingController(text: carType);
    final number = TextEditingController(text: plate);
    final result = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => AlertDialog(
        title: const Text('بيانات السيارة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: type, textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'نوع السيارة')),
            const SizedBox(height: 12),
            TextField(controller: number,
              decoration: const InputDecoration(labelText: 'رقم اللوحة')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حفظ')),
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
      useRootNavigator: true,
      builder: (dialogContext) => AlertDialog(
        title: const Text('عداد السيارة والزيت'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: current, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'العداد الحالي (كم)')),
          const SizedBox(height: 12),
          TextField(controller: next, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'عداد تغيير الزيت القادم')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حفظ')),
        ],
      ),
    );
    if (result == true && mounted) {
      final c = int.tryParse(current.text.trim());
      final n = int.tryParse(next.text.trim());
      if (c == null || n == null || c < 0 || n < 0) {
        message('يرجى إدخال أرقام صحيحة');
      } else {
        setState(() { currentKm = c; nextOilKm = n; });
        await saveData();
        message('تم حفظ بيانات العداد');
      }
    }
    current.dispose();
    next.dispose();
  }

  Future<void> addExpense({int? editIndex}) async {
    final old = editIndex == null ? null : expenses[editIndex];
    final amount = TextEditingController(text: old == null ? '' : '${old['amount'] ?? ''}');
    final km = TextEditingController(text: old == null ? '' : '${old['km'] ?? ''}');
    final notes = TextEditingController(text: old == null ? '' : '${old['notes'] ?? ''}');
    const categories = ['وقود', 'زيت', 'صيانة', 'تصليح', 'إطارات', 'غسيل', 'أخرى'];
    String category = categories.contains(old?['category']) ? old!['category'] as String : categories.first;
    DateTime date = DateTime.tryParse('${old?['date'] ?? ''}') ?? DateTime.now();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refreshDialog) => AlertDialog(
          title: Text(old == null ? 'إضافة مصروف' : 'تعديل المصروف'),
          content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'الفئة'),
                items: categories.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) { if (v != null) refreshDialog(() => category = v); },
              ),
              const SizedBox(height: 12),
              TextField(controller: amount, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'المبلغ بالليرة السورية')),
              const SizedBox(height: 12),
              TextField(controller: km, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'قراءة العداد (اختياري)')),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('التاريخ: ${dateFormat.format(date)}'),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: dialogContext, initialDate: date,
                    firstDate: DateTime(2000), lastDate: DateTime(2100));
                  if (picked != null) refreshDialog(() => date = picked);
                },
              ),
              TextField(controller: notes, maxLines: 3,
                decoration: const InputDecoration(labelText: 'الوصف والملاحظات')),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () {
              final value = int.tryParse(amount.text.trim());
              final kmText = km.text.trim();
              final kmValue = kmText.isEmpty ? null : int.tryParse(kmText);
              if (value == null || value <= 0 || (kmText.isNotEmpty && kmValue == null)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تحقق من المبلغ وقراءة العداد')));
                return;
              }
              Navigator.of(dialogContext).pop({
                'category': category, 'amount': value, 'km': kmValue,
                'date': date.toIso8601String(), 'notes': notes.text.trim()
              });
            }, child: Text(old == null ? 'إضافة' : 'حفظ التعديل')),
          ],
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        if (editIndex == null) {
          expenses.insert(0, result);
        } else if (editIndex >= 0 && editIndex < expenses.length) {
          expenses[editIndex] = result;
        }
        if (result['km'] is int) currentKm = result['km'] as int;
        final d = DateTime.parse(result['date'] as String);
        selectedMonth = DateTime(d.year, d.month);
      });
      await saveData();
      message(old == null ? 'تمت إضافة المصروف' : 'تم تعديل المصروف');
    }
    amount.dispose();
    km.dispose();
    notes.dispose();
  }

  Future<void> deleteExpense(int index) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('حذف المصروف'),
        content: const Text('هل تريد حذف هذا المصروف؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (yes == true && mounted) {
      setState(() => expenses.removeAt(index));
      await saveData();
      message('تم حذف المصروف');
    }
  }

  Future<void> choosePhoto() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (picked == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final saved = await File(picked.path).copy('${dir.path}/am_car_photo${DateTime.now().millisecondsSinceEpoch}.jpg');
      if (!mounted) return;
      setState(() => photoPath = saved.path);
      await saveData();
    } catch (e) { message('تعذر اختيار الصورة: $e'); }
  }

  List<DateTime> get availableMonths {
    final map = <String, DateTime>{};
    final now = DateTime.now();
    map[monthKey(now)] = DateTime(now.year, now.month);
    for (final e in expenses) {
      final d = DateTime.tryParse('${e['date'] ?? ''}');
      if (d != null) map[monthKey(d)] = DateTime(d.year, d.month);
    }
    final list = map.values.toList()..sort((a, b) => b.compareTo(a));
    return list;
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
        ))
      ])),
    );
    if (picked != null && mounted) setState(() => selectedMonth = picked);
  }

  Map<String, int> lastThreeMonths() {
    final now = DateTime.now();
    final result = <String, int>{};
    for (var i = 2; i >= 0; i--) {
      final d = DateTime(now.year, now.month - i);
      result[monthKey(d)] = 0;
    }
    for (final e in expenses) {
      final d = DateTime.tryParse('${e['date'] ?? ''}');
      if (d != null && result.containsKey(monthKey(d))) {
        result[monthKey(d)] = result[monthKey(d)]! + ((e['amount'] as num?)?.toInt() ?? 0);
      }
    }
    return result;
  }

  Future<void> exportExcel() async {
    try {
      final book = Excel.createExcel();
      final sheet = book['المصاريف'];
      sheet.appendRow([
        TextCellValue('التاريخ'), TextCellValue('الفئة'),
        TextCellValue('المبلغ ل.س'), TextCellValue('قراءة العداد'),
        TextCellValue('الملاحظات')
      ]);
      for (final e in expenses) {
        final d = DateTime.tryParse('${e['date'] ?? ''}');
        sheet.appendRow([
          TextCellValue(d == null ? '' : dateFormat.format(d)),
          TextCellValue('${e['category'] ?? ''}'),
          TextCellValue('${e['amount'] ?? 0}'),
          TextCellValue('${e['km'] ?? ''}'),
          TextCellValue('${e['notes'] ?? ''}')
        ]);
      }
      final bytes = book.encode();
      if (bytes == null) throw Exception('تعذر إنشاء ملف Excel');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/AM_Expenses.xlsx');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([XFile(file.path)], text: 'تقرير مصاريف السيارة A.M');
    } catch (e) { message('فشل تصدير Excel: $e'); }
  }

  Future<void> backup() async {
    try {
      final data = {
        'carType': carType, 'plate': plate, 'photoPath': photoPath,
        'currentKm': currentKm, 'nextOilKm': nextOilKm, 'expenses': expenses
      };
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/AM_Backup.json');
      await file.writeAsString(jsonEncode(data), flush: true);
      await Share.shareXFiles([XFile(file.path)], text: 'نسخة احتياطية من A.M');
    } catch (e) { message('فشل إنشاء النسخة الاحتياطية: $e'); }
  }

  Future<void> restore() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['json']);
      if (picked == null || picked.files.single.path == null) return;
      final data = jsonDecode(await File(picked.files.single.path!).readAsString()) as Map<String, dynamic>;
      setState(() {
        carType = data['carType'] ?? '';
        plate = data['plate'] ?? '';
        photoPath = data['photoPath'] ?? '';
        currentKm = (data['currentKm'] as num?)?.toInt() ?? 0;
        nextOilKm = (data['nextOilKm'] as num?)?.toInt() ?? 5000;
        expenses = (data['expenses'] as List? ?? [])
            .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        final now = DateTime.now();
        selectedMonth = DateTime(now.year, now.month);
      });
      await saveData();
      message('تمت استعادة البيانات');
    } catch (e) { message('تعذرت استعادة النسخة: $e'); }
  }

  Widget sectionCard({required String title, required Widget child}) =>
      Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)), const SizedBox(height: 12), child],
      )));

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final remaining = nextOilKm - currentKm;
    final compare = lastThreeMonths();
    final maxAmount = compare.values.fold<int>(0, (a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Image.asset(logoAsset, width: 42, height: 42, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.directions_car, size: 38)),
          const SizedBox(width: 8),
          const Text('A.M', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
        ]),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'القائمة',
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'excel') exportExcel();
              if (v == 'backup') backup();
              if (v == 'restore') restore();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'excel', child: Text('تصدير Excel')),
              PopupMenuItem(value: 'backup', child: Text('نسخة احتياطية')),
              PopupMenuItem(value: 'restore', child: Text('استعادة نسخة')),
            ],
          )
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addExpenseButton',
        onPressed: () => addExpense(),
        icon: const Icon(Icons.add),
        label: const Text('إضافة مصروف'),
      ),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        if (loadError != null) Card(child: Padding(
          padding: const EdgeInsets.all(10), child: Text(loadError!, style: const TextStyle(color: Colors.red)))),
        Card(clipBehavior: Clip.antiAlias, child: Column(children: [
          GestureDetector(
            onTap: choosePhoto,
            child: SizedBox(height: 175, width: double.infinity,
              child: photoPath.isNotEmpty && File(photoPath).existsSync()
                ? Image.file(File(photoPath), fit: BoxFit.cover)
                : Container(color: const Color(0xFFDCE8E6), child: const Center(
                    child: Icon(Icons.add_a_photo, size: 52, color: amColor))),
            ),
          ),
          ListTile(
            title: Text(carType.isEmpty ? 'أضف نوع السيارة' : carType,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
            subtitle: Text(plate.isEmpty ? 'أضف رقم اللوحة' : plate),
            trailing: IconButton(tooltip: 'تعديل بيانات السيارة',
              onPressed: () => editCar(), icon: const Icon(Icons.edit, color: amColor)),
          ),
          TextButton.icon(onPressed: choosePhoto,
            icon: const Icon(Icons.photo_library), label: const Text('اختيار صورة السيارة')),
        ])),
        const SizedBox(height: 10),
        sectionCard(title: 'عداد السيارة وتغيير الزيت', child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            Column(children: [const Text('العداد الحالي'), Text(money.format(currentKm),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))]),
            Column(children: [const Text('تغيير الزيت القادم'), Text(money.format(nextOilKm),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))]),
          ]),
          const SizedBox(height: 8),
          Text(remaining >= 0 ? 'المتبقي ${money.format(remaining)} كم لتغيير الزيت'
            : 'تجاوزت موعد تغيير الزيت بـ ${money.format(remaining.abs())} كم',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold,
              color: remaining <= 500 ? Colors.red : Colors.green)),
          Align(alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: () => editOdometer(),
              icon: const Icon(Icons.edit), label: const Text('تعديل العدادات'))),
        ])),
        const SizedBox(height: 10),
        sectionCard(title: 'إجمالي مصاريف ${monthLabel(selectedMonth)}', child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${money.format(total)} ل.س',
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold, color: amColor)),
            Text('${filteredExpenses.length} مصروف'),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(
              onPressed: selectMonth, icon: const Icon(Icons.calendar_month),
              label: const Text('اختيار شهر آخر'))),
          ])),
        const SizedBox(height: 10),
        sectionCard(title: 'مقارنة آخر 3 أشهر', child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: compare.entries.map((entry) {
            final parts = entry.key.split('-');
            final monthNum = int.tryParse(parts.last) ?? 0;
            final height = maxAmount == 0 ? 5.0 : (100.0 * entry.value / maxAmount).clamp(5.0, 100.0).toDouble();
            return Expanded(child: Column(children: [
              Text(money.format(entry.value), style: const TextStyle(fontSize: 10)),
              const SizedBox(height: 6),
              Container(height: height, width: 34,
                decoration: BoxDecoration(color: amColor, borderRadius: BorderRadius.circular(6))),
              const SizedBox(height: 5),
              Text('$monthNum'),
            ]));
          }).toList(),
        )),
        const SizedBox(height: 12),
        Row(children: [
          const Expanded(child: Text('سجل المصاريف',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          OutlinedButton.icon(onPressed: selectMonth,
            icon: const Icon(Icons.calendar_month, size: 18),
            label: Text(monthLabel(selectedMonth), style: const TextStyle(fontSize: 12))),
        ]),
        if (filteredExpenses.isEmpty)
          const Padding(padding: EdgeInsets.all(24),
            child: Center(child: Text('لا توجد مصاريف في هذا الشهر')))
        else
          ...filteredExpenses.map((item) {
            final index = expenses.indexOf(item);
            final d = DateTime.tryParse('${item['date'] ?? ''}');
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.receipt_long)),
              title: Text('${item['category'] ?? ''}'),
              subtitle: Text('${d == null ? '' : dateFormat.format(d)}  •  ${item['km'] ?? '-'} كم\n${item['notes'] ?? ''}'),
              isThreeLine: true,
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${money.format((item['amount'] as num?)?.toInt() ?? 0)} ل.س',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  onSelected: (v) {
                    if (v == 'edit') addExpense(editIndex: index);
                    if (v == 'delete') deleteExpense(index);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('تعديل')),
                    PopupMenuItem(value: 'delete', child: Text('حذف')),
                  ],
                ),
              ]),
            ));
          }),
        const SizedBox(height: 85),
      ]),
    );
  }
}
