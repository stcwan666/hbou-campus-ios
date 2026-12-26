import 'dart:convert';

import 'package:hbou_campus_ios/data/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 课表、账号与偏好设置的本地持久化。
class AppStore {
  static const _kAccount = 'hbou_account';
  static const _kPassword = 'hbou_password';
  static const _kSnapshot = 'hbou_schedule_snapshot';
  static const _kAnonId = 'hbou_usage_anon_id';
  static const _kUsageEnabled = 'hbou_usage_enabled';

  final SharedPreferences _prefs;

  AppStore(this._prefs);

  static Future<AppStore> open() async =>
      AppStore(await SharedPreferences.getInstance());

  String get account => _prefs.getString(_kAccount) ?? '';
  String get password => _prefs.getString(_kPassword) ?? '';
  bool get hasCredentials => account.isNotEmpty && password.isNotEmpty;

  Future<void> saveCredentials(String account, String password) async {
    await _prefs.setString(_kAccount, account.trim());
    await _prefs.setString(_kPassword, password);
  }

  Future<void> clearCredentials() async {
    await _prefs.remove(_kAccount);
    await _prefs.remove(_kPassword);
  }

  ScheduleSnapshot? get snapshot {
    final raw = _prefs.getString(_kSnapshot);
    if (raw == null) return null;
    try {
      return ScheduleSnapshot.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSnapshot(ScheduleSnapshot s) =>
      _prefs.setString(_kSnapshot, jsonEncode(s.toJson()));

  bool get usageEnabled => _prefs.getBool(_kUsageEnabled) ?? true;
  Future<void> setUsageEnabled(bool v) => _prefs.setBool(_kUsageEnabled, v);

  String get anonId {
    final existing = _prefs.getString(_kAnonId);
    if (existing != null && existing.isNotEmpty) return existing;
    final fresh =
        DateTime.now().microsecondsSinceEpoch.toString() +
        (_prefs.getString('hbou_device_salt') ?? 'ios');
    _prefs.setString(_kAnonId, fresh);
    return fresh;
  }
}
