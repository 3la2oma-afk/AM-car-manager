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

const String oilChangeType = 'تغيير زيت';

/// موعد الزيت بعد تسجيل تغيير جديد، أو null إن كان القيد قديماً.
int? nextOilAfterChange(
    {required int current, int? km, required int every, int? lastOilKm}) {
  // لا يُعرف العداد بعد، فلا يُحسب موعد.
  if (km == null && current <= 0) return null;
  // قديم: هناك تغيير أحدث منه، أو أن موعده التالي قد مضى أصلاً.
  if (km != null &&
      ((lastOilKm != null && km < lastOilKm) || km + every <= current)) {
    return null;
  }
  return (km ?? current) + every;
}

/// يعيد الموعد السابق عند حذف قيد تغيير الزيت الذي حدده.
int undoOilChange(int nextOil, Map<String, dynamic> record) {
  final set = record['nextOil'], previous = record['prevNextOil'];
  return set is num && previous is num && set.toInt() == nextOil
      ? previous.toInt()
      : nextOil;
}

/// عدد الكيلومترات الذي أُدخل لقيد تغيير الزيت، إن أمكن معرفته.
int? oilIntervalOf(Map<String, dynamic> record) {
  final every = record['oilEvery'], set = record['nextOil'], km = record['km'];
  if (every is num) return every.toInt();
  if (set is num && km is num && set > km) return set.toInt() - km.toInt();
  return null;
}

/// الموعد الصحيح بعد تعديل القيد الذي حدد الموعد الحالي،
/// أو null إن لم يكن هذا القيد هو الذي حدده.
int? correctedNextOil(
    {required int nextOil,
    required Map<String, dynamic> record,
    int? km,
    required int every}) {
  final set = record['nextOil'];
  if (set is! num || set.toInt() != nextOil) return null;
  if (km != null) return km + every;
  final oldEvery = oilIntervalOf(record);
  return oldEvery == null ? null : set.toInt() - oldEvery + every;
}
