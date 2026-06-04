import 'dart:convert';

import 'package:push_noti/models/user_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionStorage {
  static const _sessionKey = 'user_session';
  static const _employeeIdKey = 'employee_id';
  static const _lastNotificationKey = 'last_notification';

  static Future<void> saveSession(UserSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
    await prefs.setString(_employeeIdKey, session.employeeId);
  }

  static Future<UserSession?> getSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw == null) return null;
    return UserSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<String?> getEmployeeId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_employeeIdKey);
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    await prefs.remove(_employeeIdKey);
    await prefs.remove(_lastNotificationKey);
  }

  static Future<void> saveLastNotification(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastNotificationKey, jsonEncode(data));
  }

  static Future<Map<String, dynamic>?> getLastNotification() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastNotificationKey);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}
