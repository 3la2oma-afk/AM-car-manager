
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const AMApp());
}

class AMApp extends StatelessWidget {
  const AMApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'A.M',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xffd9232e),
        ),
        useMaterial3: true,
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
  final amount = TextEditingController();
  final car = TextEditingController(text: 'My Car');
  final expenses = <Map<String, dynamic>>[];

  String category = 'Fuel';
  String currency = 'EUR';
  bool english = false;

  double get total => expenses.fold(
    0,
    (sum, e) => sum + (e['amount'] as double),
  );

  String tr(String ar, String en) => english ? en : ar;

  Future<void> saveExpense() async {
    final value = double.tryParse(amount.text);
    if (value == null || value <= 0) return;

    final prefs = await SharedPreferences.getInstance();

    setState(() {
      expenses.add({
        'amount': value,
        'category': category,
      });
    });

    await prefs.setString(
      'expenses',
      expenses.toString(),
    );

    amount.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection:
          english ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xfff3f4f6),
        appBar: AppBar(
          backgroundColor: const Color(0xff111827),
          foregroundColor: Colors.white,
          title: const Text(
            'A.M',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              onPressed: () {
                setState(() => english = !english);
              },
              icon: const Icon(Icons.language),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xff111827),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: car,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                    ),
                    decoration: InputDecoration(
                      hintText: tr('نوع سيارتك', 'Your car'),
                      hintStyle: const TextStyle(
                        color: Colors.white70,
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    tr('مصاريف هذا الشهر', 'Monthly expenses'),
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${total.toStringAsFixed(2)} $currency',
                    style: const TextStyle(
                      color: Colors.lightBlueAccent,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Text(
                      tr('إضافة مصروف جديد', 'Add new expense'),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: category,
                      decoration: InputDecoration(
                        labelText: tr('نوع المصروف', 'Category'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        'Fuel',
                        'Maintenance',
                        'Wash',
                        'Oil',
                        'Tires',
                        'Other',
                      ].map((item) {
                        return DropdownMenuItem(
                          value: item,
                          child: Text(item),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => category = v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amount,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: tr('المبلغ', 'Amount'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 15),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: saveExpense,
                        child: Text(
                          tr('حفظ المصروف', 'Save expense'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      tr('سجل المصاريف', 'Expense history'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ...expenses.map((e) => ListTile(
                      leading: const Icon(Icons.directions_car),
                      title: Text(e['category']),
                      trailing: Text(
                        '${e['amount']} $currency',
                      ),
                    )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
