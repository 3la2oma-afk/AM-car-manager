/// العملة: الليرة الجديدة تساوي 100 ليرة قديمة.
const int oldPerNew = 100;

/// يقرّب إلى خانتين، ويعيد عدداً صحيحاً إن لم يبقَ كسر.
num cleanAmount(double value) {
  final r = (value * 100).round() / 100;
  return r == r.roundToDouble() ? r.toInt() : r;
}

/// يحوّل المبالغ في السجلات إلى العملة المختارة.
void convertRecords(List<Map<String, dynamic>> records, {required bool toNew}) {
  for (final record in records) {
    for (final key in ['amount', 'literPrice']) {
      final value = record[key];
      if (value is num) {
        record[key] = cleanAmount(
            toNew ? value / oldPerNew : (value * oldPerNew).toDouble());
      }
    }
  }
}
