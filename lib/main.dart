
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
  bool arabic = true;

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

  String tr(String ar, String en) => arabic ? ar : en;

  String monthKey(DateTime date) =>
      DateFormat('yyyy-MM').format(date);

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

    if (arabic) {
      return '${arabicMonths[date.month - 1]} ${date.year}';
    }

    return DateFormat('MMMM yyyy', 'en').format(date);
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
    arabic = prefs!.getBool('arabic') ?? true;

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
    await prefs!.setBool('arabic', arabic);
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
        title: Text(tr('بيانات السيارة', 'Car details')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: typeController,
              decoration: InputDecoration(
                labelText: tr('نوع السيارة', 'Car type'),
              ),
            ),
            TextField(
              controller: plateController,
              decoration: InputDecoration(
                labelText: tr('رقم اللوحة', 'Plate number'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('إلغاء', 'Cancel')),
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
            child: Text(tr('حفظ', 'Save')),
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
        title: Text(tr('عداد السيارة والزيت', 'Odometer and oil')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('العداد الحالي (كم)', 'Current km'),
              ),
            ),
            TextField(
              controller: nextController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr(
                  'عداد تغيير الزيت القادم',
                  'Next oil change km',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('إلغاء', 'Cancel')),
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
            child: Text(tr('حفظ', 'Save')),
          ),
        ],
      ),
    );
  }

  // إضافة مصروف جديد أو تعديل مصروف موجود.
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
      tr('وقود', 'Fuel'),
      tr('زيت', 'Oil'),
      tr('صيانة', 'Maintenance'),
      tr('تصليح', 'Repair'),
      tr('إطارات', 'Tires'),
      tr('غسيل', 'Car wash'),
      tr('أخرى', 'Other'),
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
            editing
                ? tr('تعديل المصروف', 'Edit expense')
                : tr('إضافة مصروف', 'Add expense'),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: InputDecoration(
                    labelText: tr('الفئة', 'Category'),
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
                  decoration: InputDecoration(
                    labelText: tr(
                      'المبلغ بالليرة السورية',
                      'Amount in SYP',
                    ),
                  ),
                ),
                TextField(
                  controller: kmController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: tr(
                      'قراءة العداد (اختياري)',
                      'Odometer (optional)',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${tr('التاريخ', 'Date')}: '
                    '${DateFormat('yyyy-MM-dd').format(date)}',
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
                  decoration: InputDecoration(
                    labelText: tr(
                      'الوصف والملاحظات',
                      'Description and notes',
                    ),
                    hintText: tr(
                      'اكتب تفاصيل المصروف هنا',
                      'Write expense details here',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () async {
                final amount = int.tryParse(amountController.text);

                if (amount == null || amount <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        tr('أدخل مبلغاً صحيحاً', 'Enter a valid amount'),
                      ),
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
                    SnackBar(
                      content: Text(
                        tr(
                          'قراءة العداد غير صحيحة',
                          'Invalid odometer reading',
                        ),
                      ),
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
                editing
                    ? tr('حفظ التعديل', 'Save changes')
                    : tr('إضافة', 'Add'),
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
        title: Text(tr('حذف المصروف', 'Delete expense')),
        content: Text(
          tr(
            'هل أنت متأكد من حذف هذا المصروف؟',
            'Are you sure you want to delete this expense?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('حذف', 'Delete')),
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
      SnackBar(
        content: Text(tr('تم حذف المصروف', 'Expense deleted')),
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
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr('اختر الشهر', 'Select month'),
                style: const TextStyle(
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
    final sheet = excel['Expenses'];

    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Category'),
      TextCellValue('Amount SYP'),
      TextCellValue('Odometer'),
      TextCellValue('Notes'),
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
      text: tr(
        'تقرير مصاريف السيارة A.M',
        'A.M car expenses report',
      ),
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
      'arabic': arabic,
    };

    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/AM_Backup.json');

    await file.writeAsString(
      jsonEncode(data),
      flush: true,
    );

    await Share.shareXFiles(
      [XFile(file.path)],
      text: tr('نسخة احتياطية من A.M', 'A.M backup'),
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
        arabic = data['arabic'] ?? true;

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
        SnackBar(
          content: Text(
            tr('تمت استعادة البيانات', 'Backup restored'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'ملف النسخة الاحتياطية غير صالح',
              'Invalid backup file',
            ),
          ),
        ),
      );
    }
  }

  Map<String, int> monthlyTotals(int months) {
    final now = DateTime.now();
    final result = <String, int>{};

    for (int i = months - 1; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      final key = DateFormat('yyyy-MM').format(date);
      result[key] = 0;
    }

    for (final item in expenses) {
      final date = DateTime.tryParse(
        item['date']?.toString() ?? '',
      );
      if (date == null) continue;

      final key = DateFormat('yyyy-MM').format(date);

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
            Text(
              tr(
                'مقارنة المصاريف الشهرية',
                'Monthly expense comparison',
              ),
              style: const TextStyle(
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
                        entry.key.substring(5),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                'المقارنة لآخر 3 أشهر',
                'Comparison for the last 3 months',
              ),
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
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
          '  •  ${item['km'] ?? '-'} km\n'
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
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'edit',
                  child: Text(tr('تعديل', 'Edit')),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(tr('حذف', 'Delete')),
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
      textDirection: arabic
          ? ui.TextDirection.rtl
          : ui.TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Image.asset(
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
            IconButton(
              tooltip: tr('تغيير اللغة', 'Change language'),
              onPressed: () async {
                setState(() => arabic = !arabic);
                await saveData();
              },
              icon: const Icon(Icons.language),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'backup') createBackup();
                if (value == 'restore') restoreBackup();
                if (value == 'excel') exportExcel();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'excel',
                  child: Text(tr('تصدير Excel', 'Export Excel')),
                ),
                PopupMenuItem(
                  value: 'backup',
                  child: Text(tr('نسخة احتياطية', 'Backup')),
                ),
                PopupMenuItem(
                  value: 'restore',
                  child: Text(tr('استعادة نسخة', 'Restore backup')),
                ),
              ],
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: addExpense,
          icon: const Icon(Icons.add),
          label: Text(tr('إضافة مصروف', 'Add expense')),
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
                          ? tr('أضف نوع السيارة', 'Add car type')
                          : carType,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    subtitle: Text(
                      plate.isEmpty
                          ? tr('أضف رقم اللوحة', 'Add plate number')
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
                    label: Text(
                      tr('اختيار صورة السيارة', 'Choose car photo'),
                    ),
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
                      tr('عداد السيارة', 'Car odometer'),
                      editOdometer,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            Text(tr('العداد الحالي', 'Current km')),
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
                            Text(
                              tr(
                                'تغيير الزيت القادم',
                                'Next oil change',
                              ),
                            ),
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
                          ? tr(
                              'المتبقي $remaining كم لتغيير الزيت',
                              '$remaining km until oil change',
                            )
                          : tr(
                              'تجاوزت موعد تغيير الزيت بـ ${remaining.abs()} كم',
                              'Oil change overdue by ${remaining.abs()} km',
                            ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: oilWarning ? Colors.red : Colors.green,
                      ),
                    ),
                    if (oilWarning) ...[
                      const SizedBox(height: 8),
                      Text(
                        tr(
                          'تنبيه: اقترب موعد تغيير الزيت!',
                          'Warning: Oil change is due soon!',
                        ),
                        style: const TextStyle(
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
                    Text(
                      tr('إجمالي مصاريف شهر', 'Expenses total for'),
                    ),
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
                      '${filteredExpenses.length} '
                      '${tr('مصروف', 'expenses')}',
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
                Expanded(
                  child: Text(
                    tr('سجل المصاريف', 'Expense history'),
                    style: const TextStyle(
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
              Padding(
                padding: const EdgeInsets.all(25),
                child: Center(
                  child: Text(
                    tr(
                      'لا توجد مصاريف في هذا الشهر',
                      'No expenses in this month',
                    ),
                  ),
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
