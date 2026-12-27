import 'dart:convert';
import 'dart:math';

import 'package:android_id/android_id.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المفتاح العام فقط. المفتاح الخاص موجود في أداة البائع ولا يُرفع أبداً.
const String _publicKey = 'hpeTtYzoAaTuKqRqVy+dQFVorO897chHNJJCEl0K1TI=';
/// عدد القيود المسموح بها في النسخة التجريبية (مصروف أو صيانة).
const int trialRecords = 2;

int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// يعيد يوم انتهاء الرمز إن كان صحيحاً لهذا الجهاز، وإلا null.
Future<int?> verifyCode(String code, String deviceId) async {
  try {
    var clean = code.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    clean = base64Url.normalize(clean);
    final bytes = base64Url.decode(clean);
    if (bytes.length != 66) return null;
    final expiry = (bytes[0] << 8) | bytes[1];
    final ok = await Ed25519().verify(
      utf8.encode('AM1|$deviceId|$expiry'),
      signature: Signature(
        bytes.sublist(2),
        publicKey: SimplePublicKey(
          base64.decode(_publicKey),
          type: KeyPairType.ed25519,
        ),
      ),
    );
    return ok ? expiry : null;
  } catch (_) {
    return null;
  }
}

class License {
  License._(this._prefs, this.deviceId);

  /// للاختبارات فقط.
  @visibleForTesting
  License.forTest(this._prefs, this.deviceId);

  final SharedPreferences _prefs;
  final String deviceId;
  int? _codeExpiry;

  static Future<License> load(SharedPreferences prefs) async {
    String? source;
    try {
      source = await const AndroidId().getId();
    } catch (_) {}
    if (source == null || source.isEmpty) {
      source = prefs.getString('installId') ??
          '${Random.secure().nextInt(1 << 31)}';
      await prefs.setString('installId', source);
    }
    final hash = await Sha256().hash(utf8.encode('am:$source'));
    var n = 0;
    for (final b in hash.bytes.take(5)) {
      n = n * 256 + b;
    }
    final license = License._(prefs, '$n'.padLeft(13, '0'));
    final saved = prefs.getString('license');
    if (saved != null) {
      license._codeExpiry = await verifyCode(saved, license.deviceId);
    }
    await license._touch();
    return license;
  }

  /// آخر يوم شوهد، كي لا يفيد إرجاع تاريخ الهاتف.
  Future<void> _touch() async {
    final now = dayNumber(DateTime.now());
    if (now > (_prefs.getInt('lastDay') ?? 0)) {
      await _prefs.setInt('lastDay', now);
    }
  }

  int get _today =>
      max(dayNumber(DateTime.now()), _prefs.getInt('lastDay') ?? 0);

  /// تاريخ الهاتف أقدم من يوم رآه التطبيق سابقاً.
  bool get clockWentBack =>
      dayNumber(DateTime.now()) < (_prefs.getInt('lastDay') ?? 0);

  bool get subscribed => _codeExpiry != null;

  int get expiryDay => _codeExpiry ?? 0;

  int get daysLeft => subscribed ? max(0, expiryDay - _today + 1) : 0;

  bool get active => daysLeft > 0;

  int get trialLeft => max(0, trialRecords - (_prefs.getInt('trialUsed') ?? 0));

  /// يتذكر أكبر عدد قيود وصل إليه، كي لا يعيد الحذفُ التجربة.
  Future<void> noteRecords(int count) async {
    if (!subscribed && count > (_prefs.getInt('trialUsed') ?? 0)) {
      await _prefs.setInt('trialUsed', count);
    }
  }

  /// المشترك يكتب حتى انتهاء المدة. التجربة تضيف قيدين وتعدّلهما.
  bool canWrite({required bool editing}) =>
      subscribed ? active : editing || trialLeft > 0;

  Future<bool> activate(String code) async {
    final expiry = await verifyCode(code, deviceId);
    if (expiry == null) return false;
    // الرمز القديم لا يعيد ضبط آخر يوم، وإلا نفع إرجاع تاريخ الهاتف.
    final best = max(_prefs.getInt('bestExpiry') ?? 0, _codeExpiry ?? 0);
    final isNew = expiry > best;
    final today = isNew ? dayNumber(DateTime.now()) : _today;
    if (expiry < today) return false;
    // رمز أقدم لا يقصّر اشتراكاً سارياً.
    if (active && expiry < expiryDay) return false;
    await _prefs.setString('license', code);
    if (isNew) {
      await _prefs.setInt('bestExpiry', expiry);
      await _prefs.setInt('lastDay', today);
    }
    _codeExpiry = expiry;
    return true;
  }
}
