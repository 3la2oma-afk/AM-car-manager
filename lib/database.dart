import 'dart:convert';

import 'package:sqflite/sqflite.dart';

typedef Records = List<Map<String, dynamic>>;

/// سجلات المصاريف والصيانة في قاعدة SQLite.
/// كل حفظ معاملة واحدة: إما أن يُكتب كله أو لا يتغير شيء.
class RecordStore {
  /// للاختبارات فقط.
  static String? testPath;
  static Database? _db;

  static Future<Database> _open() async => _db ??= await openDatabase(
        testPath ?? '${await getDatabasesPath()}/am_records.db',
        version: 1,
        onCreate: (db, _) async {
          // NUMERIC يُبقي العدد الصحيح صحيحاً والكسري كسرياً.
          await db.execute('CREATE TABLE records('
              'id INTEGER PRIMARY KEY, kind TEXT NOT NULL, date TEXT, '
              'title TEXT, amount NUMERIC, km NUMERIC, liters NUMERIC, '
              'literPrice NUMERIC, notes TEXT, extra TEXT)');
          await db.execute('CREATE INDEX records_date ON records(kind, date)');
          await db.execute('CREATE TABLE meta(name TEXT PRIMARY KEY)');
        },
      );

  static Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// هل نُقلت بيانات النسخ القديمة إلى القاعدة؟
  static Future<bool> isFilled() async =>
      (await (await _open()).query('meta')).isNotEmpty;

  static Future<Records> load({required bool maintenance}) async {
    final rows = await (await _open()).query(
      'records',
      where: 'kind = ?',
      whereArgs: [maintenance ? 'm' : 'e'],
      orderBy: 'id',
    );
    final titleKey = maintenance ? 'type' : 'category';
    return [
      for (final row in rows)
        {
          if (row['extra'] != null)
            ...jsonDecode(row['extra'] as String) as Map<String, dynamic>,
          if (row['title'] != null) titleKey: row['title'],
          'amount': row['amount'],
          'km': row['km'],
          'date': row['date'],
          if (row['liters'] != null) 'liters': row['liters'],
          if (row['literPrice'] != null) 'literPrice': row['literPrice'],
          if (row['notes'] != null) 'notes': row['notes'],
        },
    ];
  }

  static Future<void> save(Records expenses, Records maintenance) async {
    final db = await _open();
    await db.transaction((txn) async {
      final batch = txn.batch();
      batch.delete('records');
      for (final (kind, records) in [('e', expenses), ('m', maintenance)]) {
        final titleKey = kind == 'm' ? 'type' : 'category';
        for (final record in records) {
          final extra = {...record}..removeWhere((key, _) => {
                titleKey,
                'amount',
                'km',
                'date',
                'liters',
                'literPrice',
                'notes',
              }.contains(key));
          batch.insert('records', {
            'kind': kind,
            'date': record['date'],
            'title': record[titleKey],
            'amount': record['amount'],
            'km': record['km'],
            'liters': record['liters'],
            'literPrice': record['literPrice'],
            'notes': record['notes'],
            'extra': extra.isEmpty ? null : jsonEncode(extra),
          });
        }
      }
      batch.insert('meta', {'name': 'filled'},
          conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }
}
