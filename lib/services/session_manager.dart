import 'package:shared_preferences/shared_preferences.dart';

/// Equivalent of `getSharedPreferences("AppPrefs", MODE_PRIVATE)` on Android --
/// persists the logged-in session so it survives app restarts.
class SessionManager {
  static const _keyToken = 'auth_token';
  static const _keyIsAdmin = 'is_admin';
  static const _keyOperatorName = 'operator_name';
  static const _keyOperatorId = 'my_operator_id';
  static const _keySortCriteria = 'stock_sort_criteria';

  static Future<void> saveSession({
    required String token,
    required bool isAdmin,
    required String username,
    required int operatorId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
    await prefs.setBool(_keyIsAdmin, isAdmin);
    await prefs.setString(_keyOperatorName, username);
    await prefs.setInt(_keyOperatorId, operatorId);
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken);
  }

  static Future<bool> getIsAdmin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsAdmin) ?? false;
  }

  static Future<String?> getOperatorName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyOperatorName);
  }

  /// The logged-in operator's own ID -- used to resolve "self" when a
  /// non-admin changes their own password without needing the full
  /// operator list.
  static Future<int> getOperatorId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyOperatorId) ?? -1;
  }

  /// Equivalent of HomeActivity.kt's saved "stock_sort_criteria" preference.
  /// One of: NAME_ASC, ID_ASC, ID_DESC, UPDATE_DESC. Defaults to ID_ASC.
  static Future<String> getSortCriteria() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keySortCriteria) ?? 'ID_ASC';
  }

  static Future<void> setSortCriteria(String criteria) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySortCriteria, criteria);
  }

  /// Equivalent of HomeActivity.kt's performCleanExit -- clears the session on logout.
  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyIsAdmin);
    await prefs.remove(_keyOperatorName);
    await prefs.remove(_keyOperatorId);
    // Sort criteria is a display preference, not session state -- intentionally kept across logout.
  }
}
