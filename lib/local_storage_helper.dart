import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageHelper {
  static const String _checkInKey = 'check_in_records';
  static const String _finishClassKey = 'finish_class_records';

  static Future<void> saveCheckIn(Map<String, dynamic> data) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> records = prefs.getStringList(_checkInKey) ?? <String>[];

    records.add(jsonEncode(data));
    await prefs.setStringList(_checkInKey, records);
  }

  static Future<void> saveFinishClass(Map<String, dynamic> data) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> records =
        prefs.getStringList(_finishClassKey) ?? <String>[];

    records.add(jsonEncode(data));
    await prefs.setStringList(_finishClassKey, records);
  }

  static Future<List<Map<String, dynamic>>> getAllCheckIns() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> records = prefs.getStringList(_checkInKey) ?? <String>[];

    return _decodeRecords(records);
  }

  static Future<List<Map<String, dynamic>>> getAllFinishRecords() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> records =
        prefs.getStringList(_finishClassKey) ?? <String>[];

    return _decodeRecords(records);
  }

  static List<Map<String, dynamic>> _decodeRecords(List<String> records) {
    final List<Map<String, dynamic>> decoded = <Map<String, dynamic>>[];

    for (final String item in records) {
      try {
        final dynamic value = jsonDecode(item);
        if (value is Map<String, dynamic>) {
          decoded.add(value);
        }
      } catch (_) {
        // Ignore invalid JSON records in prototype mode.
      }
    }

    return decoded;
  }
}
