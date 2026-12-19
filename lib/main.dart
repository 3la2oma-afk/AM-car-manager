import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';

void main() {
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
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      builder: (context, child) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF167D70),
        scaffoldBackgroundColor: const Color(0xFFF4F6F7),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF167D70),
          elevation: 1,
        ),
      ),
      home: const HomePage(),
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

  String carType = '';
  String plate = '';
  String photoPath = '';

  int currentKm = 0;
  int nextOilKm = 5000;

  List<Map<String, dynamic>> expenses = [];

  DateTime selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );

  final moneyFormat = NumberFormat('#,##0', 'en_US');

  String monthKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}';

  String monthName(DateTime date) {
    const arabicMonths = [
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

    return '${date.month} - ${arabicMonths[date.month - 1]} ${date.year}';
  }

  bool isSameMonth(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month;
  }

  List<Map<String, dynamic>> get filteredExpenses {
    return expenses.where((item) {
      final date = DateTime.tryParse(
        item['date']?.toString() ?? '',
      );
      if (date == null) return false;
      return isSameMonth(date, selectedMonth);
    }).toList();
  }

  int get total {
    return filteredExpenses.fold(
      0,
      (sum, item) =>
          sum + ((item['amount'] as num?)?.toInt() ?? 0),
    );
  }

  List<DateTime> get availableMonths {
    final months = <String, DateTime>{};

    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    months[monthKey(current)] = current;

    for (final item in expenses) {
      final date = DateTime.tryParse(
        item['date']?.toString() ?? '',
      );

      if (date != null) {
        final month = DateTime(date.year, date.month);
        months[monthKey(month)] = month;
      }
    }

    final result = months.values.toList();
    result.sort((a, b) => b.compareTo(a));
    return result;
  }

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    prefs = await SharedPreferences.getInstance();

    carType = prefs!.getString('carType') ?? '';
    plate = prefs!.getString('plate') ?? '';
    photoPath = prefs!.getString('photoPath') ?? '';
    currentKm = prefs!.getInt('currentKm') ?? 0;
    nextOilKm = prefs!.getInt('nextOilKm') ?? 5000;

    final raw = prefs!.getString('expenses');

    if (raw != null) {
      final decoded = jsonDecode(raw) as List;
      expenses = decoded
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    if (mounted) {
      setState(() {
        selectedMonth = DateTime(
          DateTime.now().year,
          DateTime.now().month,
        );
        loading = false;
      });
    }
  }

  Future<void> saveData() async {
    await prefs!.setString('carType', carType);
    await prefs!.setString('plate', plate);
    await prefs!.setString('photoPath', photoPath);
    await prefs!.setInt('currentKm', currentKm);
    await prefs!.setInt('nextOilKm', nextOilKm);
    await prefs!.setString('expenses', jsonEncode(expenses));
  }

  Future<void> choosePhoto() async {
    final picker = ImagePicker();

    final image = await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (image == null) return;

    final directory = await getApplicationDocumentsDirectory();

    final saved = await File(image.path).copy(
      '${directory.path}/car_photo.jpg',
    );

    setState(() {
      photoPath = saved.path;
    });

    await saveData();
  }

  Future<void> editCar() async {
    final typeController = TextEditingController(text: carType);
    final plateController = TextEditingController(text: plate);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('بيانات السيارة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: typeController,
              decoration: const InputDecoration(
                labelText: 'نوع السيارة',
              ),
            ),
            TextField(
              controller: plateController,
              decoration: const InputDecoration(
                labelText: 'رقم اللوحة',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () async {
              setState(() {
                carType = typeController.text.trim();
                plate = plateController.text.trim();
              });

              await saveData();

              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> editOdometer() async {
    final currentController =
        TextEditingController(text: currentKm.toString());

    final nextController =
        TextEditingController(text: nextOilKm.toString());

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('عداد السيارة والزيت'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'العداد الحالي (كم)',
              ),
            ),
            TextField(
              controller: nextController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'عداد تغيير الزيت القادم',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () async {
              setState(() {
                currentKm =
                    int.tryParse(currentController.text) ?? currentKm;
                nextOilKm =
                    int.tryParse(nextController.text) ?? nextOilKm;
              });

              await saveData();

              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> addExpense({int? editIndex}) async {
    final oldItem =
        editIndex == null ? null : expenses[editIndex];

    final editing = editIndex != null;

    final amountController = TextEditingController(
      text: editing ? oldItem!['amount'].toString() : '',
    );

    final notesController = TextEditingController(
      text: editing ? (oldItem!['notes'] ?? '').toString() : '',
    );

    final kmController = TextEditingController(
      text: editing ? (oldItem!['km'] ?? '').toString() : '',
    );

    final categories = [
      'وقود',
      'زيت',
      'صيانة',
      'تصليح',
      'إطارات',
      'غسيل',
      'أخرى',
    ];

    String category = editing
        ? (oldItem!['category']?.toString() ?? categories.first)
        : categories.first;

    if (!categories.contains(category)) {
      category = categories.last;
    }

    DateTime date = editing
        ? DateTime.tryParse(oldItem!['date']?.toString() ?? '') ??
            DateTime.now()
        : DateTime.now();

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: Text(
            editing ? 'تعديل المصروف' : 'إضافة مصروف',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(
                    labelText: 'الفئة',
                  ),
                  items: categories
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(c),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      updateDialog(() => category = v);
                    }
                  },
                ),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'المبلغ بالليرة السورية',
                  ),
                ),
                TextField(
                  controller: kmController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'قراءة العداد (اختياري)',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'التاريخ: ${DateFormat('yyyy-MM-dd').format(date)}',
                  ),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );

                    if (selected != null) {
                      updateDialog(() => date = selected);
                    }
                  },
                ),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'الوصف والملاحظات',
                    hintText: 'اكتب تفاصيل المصروف هنا',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                final amount = int.tryParse(amountController.text);

                if (amount == null || amount <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('أدخل مبلغاً صحيحاً'),
                    ),
                  );
                  return;
                }

                final kmText = kmController.text.trim();
                final km = kmText.isEmpty
                    ? null
                    : int.tryParse(kmText);

                if (kmText.isNotEmpty && km == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('قراءة العداد غير صحيحة'),
                    ),
                  );
                  return;
                }

                final newItem = <String, dynamic>{
                  'category': category,
                  'amount': amount,
                  'km': km,
                  'date': date.toIso8601String(),
                  'notes': notesController.text.trim(),
                };

                setState(() {
                  if (editIndex != null) {
                    expenses[editIndex] = newItem;
                  } else {
                    expenses.insert(0, newItem);
                  }

                  if (km != null) {
                    currentKm = km;
                  }

                  selectedMonth = DateTime(date.year, date.month);
                });

                await saveData();

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              child: Text(
                editing ? 'حفظ التعديل' : 'إضافة',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> deleteExpense(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف المصروف'),
        content: const Text(
          'هل أنت متأكد من حذف هذا المصروف؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      expenses.removeAt(index);
    });

    await saveData();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حذف المصروف'),
      ),
    );
  }

  Future<void> selectExpenseMonth() async {
    final months = availableMonths;

    final selected = await showModalBottomSheet<DateTime>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'اختر الشهر',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...months.map(
              (month) => ListTile(
                leading: Icon(
                  isSameMonth(month, selectedMonth)
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: const Color(0xFF167D70),
                ),
                title: Text(monthName(month)),
                onTap: () => Navigator.pop(sheetContext, month),
              ),
            ),
          ],
        ),
      ),
    );

    if (selected != null) {
      setState(() {
        selectedMonth = selected;
      });
    }
  }

  Future<void> exportExcel() async {
    final excel = Excel.createExcel();
    final sheet = excel['المصاريف'];

    sheet.appendRow([
      TextCellValue('التاريخ'),
      TextCellValue('الفئة'),
      TextCellValue('المبلغ ل.س'),
      TextCellValue('قراءة العداد'),
      TextCellValue('الملاحظات'),
    ]);

    for (final item in expenses) {
      final date = DateTime.tryParse(
        item['date']?.toString() ?? '',
      );

      sheet.appendRow([
        TextCellValue(
          date == null
              ? ''
              : DateFormat('yyyy-MM-dd').format(date),
        ),
        TextCellValue(item['category']?.toString() ?? ''),
        TextCellValue(item['amount']?.toString() ?? '0'),
        TextCellValue(item['km']?.toString() ?? ''),
        TextCellValue(item['notes']?.toString() ?? ''),
      ]);
    }

    final bytes = excel.encode();
    if (bytes == null) return;

    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/AM_Expenses.xlsx');

    await file.writeAsBytes(bytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'تقرير مصاريف السيارة A.M',
    );
  }

  Future<void> createBackup() async {
    final data = {
      'carType': carType,
      'plate': plate,
      'photoPath': photoPath,
      'currentKm': currentKm,
      'nextOilKm': nextOilKm,
      'expenses': expenses,
    };

    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/AM_Backup.json');

    await file.writeAsString(
      jsonEncode(data),
      flush: true,
    );

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'نسخة احتياطية من A.M',
    );
  }

  Future<void> restoreBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );

    if (result == null || result.files.single.path == null) {
      return;
    }

    try {
      final content =
          await File(result.files.single.path!).readAsString();

      final data = jsonDecode(content) as Map<String, dynamic>;

      setState(() {
        carType = data['carType'] ?? '';
        plate = data['plate'] ?? '';
        currentKm = data['currentKm'] ?? 0;
        nextOilKm = data['nextOilKm'] ?? 5000;

        expenses = (data['expenses'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        photoPath = data['photoPath'] ?? '';

        selectedMonth = DateTime(
          DateTime.now().year,
          DateTime.now().month,
        );
      });

      await saveData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تمت استعادة البيانات'),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ملف النسخة الاحتياطية غير صالح'),
        ),
      );
    }
  }

  Map<String, int> monthlyTotals(int months) {
    final now = DateTime.now();
    final result = <String, int>{};

    for (int i = months - 1; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      final key = monthKey(date);
      result[key] = 0;
    }

    for (final item in expenses) {
      final date = DateTime.tryParse(
        item['date']?.toString() ?? '',
      );
      if (date == null) continue;

      final key = monthKey(date);

      if (result.containsKey(key)) {
        result[key] =
            result[key]! + ((item['amount'] as num?)?.toInt() ?? 0);
      }
    }

    return result;
  }

  Widget sectionTitle(String title, VoidCallback action) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        IconButton(
          onPressed: action,
          icon: const Icon(Icons.edit),
        ),
      ],
    );
  }

  Widget buildComparison() {
    final values = monthlyTotals(3);

    final maxValue = values.values.fold<int>(
      0,
      (a, b) => a > b ? a : b,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'مقارنة المصاريف الشهرية',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: values.entries.map((entry) {
                final height = maxValue == 0
                    ? 5.0
                    : 110.0 * entry.value / maxValue;

                final parts = entry.key.split('-');
                final monthNumber = int.parse(parts[1]);

                return Expanded(
                  child: Column(
                    children: [
                      Text(
                        moneyFormat.format(entry.value),
                        style: const TextStyle(fontSize: 11),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: height.clamp(5.0, 110.0),
                        width: 35,
                        decoration: BoxDecoration(
                          color: const Color(0xFF167D70),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        monthNumber.toString(),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            const Text(
              'المقارنة لآخر 3 أشهر',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void showLogoPreview() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => Dialog(
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: InteractiveViewer(
                child: Image.asset(
                  'file_00000000d82481f4a99ea1e7ba3d8ad2.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            IconButton(
              tooltip: 'إغلاق',
              onPressed: () => Navigator.pop(dialogContext),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildExpense(Map<String, dynamic> item) {
    final date = DateTime.tryParse(
      item['date']?.toString() ?? '',
    );
    final index = expenses.indexOf(item);

    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.receipt_long),
        ),
        title: Text(item['category']?.toString() ?? ''),
        subtitle: Text(
          '${date == null ? '' : DateFormat('yyyy-MM-dd').format(date)}'
          '  •  ${item['km'] ?? '-'} كم\n'
          '${item['notes'] ?? ''}',
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${moneyFormat.format(item['amount'])} ل.س',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  addExpense(editIndex: index);
                } else if (value == 'delete') {
                  deleteExpense(index);
                }
              },
              itemBuilder: (context) => const [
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
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final remaining = nextOilKm - currentKm;
    final oilWarning = remaining <= 500;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              GestureDetector(
                onTap: showLogoPreview,
                child: Image.asset(
                  'file_00000000d82481f4a99ea1e7ba3d8ad2.png',
                  width: 45,
                  height: 45,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.directions_car,
                      size: 40,
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'A.M',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'backup') createBackup();
                if (value == 'restore') restoreBackup();
                if (value == 'excel') exportExcel();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'excel',
                  child: Text('تصدير Excel'),
                ),
                PopupMenuItem(
                  value: 'backup',
                  child: Text('نسخة احتياطية'),
                ),
                PopupMenuItem(
                  value: 'restore',
                  child: Text('استعادة نسخة'),
                ),
              ],
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: addExpense,
          icon: const Icon(Icons.add),
          label: const Text('إضافة مصروف'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  GestureDetector(
                    onTap: choosePhoto,
                    child: SizedBox(
                      height: 185,
                      width: double.infinity,
                      child: photoPath.isNotEmpty &&
                              File(photoPath).existsSync()
                          ? Image.file(
                              File(photoPath),
                              fit: BoxFit.cover,
                            )
                          : Container(
                              color: const Color(0xFFDCE8E6),
                              child: const Center(
                                child: Icon(
                                  Icons.add_a_photo,
                                  size: 55,
                                  color: Color(0xFF167D70),
                                ),
                              ),
                            ),
                    ),
                  ),
                  ListTile(
                    title: Text(
                      carType.isEmpty
                          ? 'أضف نوع السيارة'
                          : carType,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    subtitle: Text(
                      plate.isEmpty
                          ? 'أضف رقم اللوحة'
                          : plate,
                    ),
                    trailing: IconButton(
                      onPressed: editCar,
                      icon: const Icon(Icons.edit),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: choosePhoto,
                    icon: const Icon(Icons.photo_library),
                    label: const Text('اختيار صورة السيارة'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    sectionTitle(
                      'عداد السيارة',
                      editOdometer,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            const Text('العداد الحالي'),
                            const SizedBox(height: 6),
                            Text(
                              moneyFormat.format(currentKm),
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            const Text('تغيير الزيت القادم'),
                            const SizedBox(height: 6),
                            Text(
                              moneyFormat.format(nextOilKm),
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 25),
                    Text(
                      remaining >= 0
                          ? 'المتبقي $remaining كم لتغيير الزيت'
                          : 'تجاوزت موعد تغيير الزيت بـ ${remaining.abs()} كم',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: oilWarning ? Colors.red : Colors.green,
                      ),
                    ),
                    if (oilWarning) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'تنبيه: اقترب موعد تغيير الزيت!',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('إجمالي مصاريف شهر'),
                    const SizedBox(height: 5),
                    Text(
                      monthName(selectedMonth),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${moneyFormat.format(total)} ل.س',
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF167D70),
                      ),
                    ),
                    Text(
                      '${filteredExpenses.length} مصروف',
                      style: const TextStyle(
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            buildComparison(),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'سجل المصاريف',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: selectExpenseMonth,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    monthName(selectedMonth),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (filteredExpenses.isEmpty)
              const Padding(
                padding: EdgeInsets.all(25),
                child: Center(
                  child: Text('لا توجد مصاريف في هذا الشهر'),
                ),
              )
            else
              ...filteredExpenses.map(buildExpense),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}
