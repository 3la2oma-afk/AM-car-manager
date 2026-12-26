/// يعيد العداد إلى القراءة السابقة عند حذف أو تصحيح القيد الذي رفعه.
///
/// [before] و[after] قراءات العداد في القيود قبل التغيير وبعده،
/// و[manual] آخر قراءة أدخلها المستخدم بيده.
int rollbackOdometer({
  required int current,
  required List<int> before,
  required List<int> after,
  int? manual,
}) {
  if (!before.contains(current) || after.contains(current)) return current;
  var best = -1;
  for (final km in [...after, if (manual != null) manual]) {
    if (km <= current && km > best) best = km;
  }
  return best < 0 ? current : best;
}

List<int> recordKms(List<Map<String, dynamic>> records) => [
      for (final r in records)
        if (r['km'] is num) (r['km'] as num).toInt(),
    ];
