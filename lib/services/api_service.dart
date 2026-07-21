import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';
import 'session_manager.dart';

/// Thrown for any non-2xx response, carrying a message suitable for display.
/// statusCode is included so callers can special-case 401 (expired session)
/// the way AuthExpiredInterceptor.kt does on the Android side.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

/// Equivalent of RetrofitClient in ApiService.kt -- one place holding the
/// backend base URL and the HTTP calls. Add more static methods here as
/// you port more of ApiService.kt's endpoints.
class ApiService {
  static const String baseUrl = 'https://inventoryapp-s3w2.onrender.com';

  /// Equivalent of TokenInterceptor.kt -- attaches the stored JWT as a
  /// Bearer token, when present.
  static Future<Map<String, String>> _authHeaders() async {
    final token = await SessionManager.getToken();
    return {
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// POST /api/login. The backend expects OAuth2PasswordRequestForm --
  /// i.e. form-encoded fields, not JSON -- same as the @FormUrlEncoded
  /// @Field annotations on the Kotlin version of this call.
  static Future<LoginResponse> login(String username, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/login'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {'username': username, 'password': password},
    );

    if (response.statusCode == 200) {
      return LoginResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }

    throw ApiException('帳密錯誤或伺服器異常 (代碼: ${response.statusCode})', statusCode: response.statusCode);
  }

  /// GET /api/stock/valuation -- current stock list per item plus the grand total.
  static Future<StockValuationResponse> getStockValuation() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/api/stock/valuation'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return StockValuationResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException('讀取庫存資料失敗 (代碼: ${response.statusCode})', statusCode: response.statusCode);
  }

  /// POST /api/transactions -- records a stock-in/stock-out transaction.
  static Future<TransactionResponse> createTransaction(TransactionRequest request) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/transactions'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode == 200) {
      return TransactionResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// FastAPI's HTTPException responses look like {"detail": "..."} -- surface
  /// that message when present (e.g. "庫存不足！當前庫存: 5, 扣除失敗。"),
  /// falling back to a generic message if the body isn't in that shape.
  static String _extractErrorDetail(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic> && body['detail'] != null) {
        return body['detail'].toString();
      }
    } catch (_) {
      // response body wasn't JSON -- fall through to the generic message
    }
    return '操作失敗 (代碼: ${response.statusCode})';
  }

  /// GET /api/operators -- lists all operators. Admin only (enforced server-side).
  static Future<List<OperatorResponse>> getAllOperators() async {
    final headers = await _authHeaders();
    final response = await http.get(Uri.parse('$baseUrl/api/operators'), headers: headers);

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.map((e) => OperatorResponse.fromJson(e as Map<String, dynamic>)).toList();
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// POST /api/operators/{operator_id}/password -- change an operator's password.
  /// Admins may change any operator's password without the old one; non-admins
  /// may only change their own, and must supply the correct old password.
  static Future<void> changePassword(int operatorId, PasswordChangeRequest request) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/operators/$operatorId/password'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// POST /api/items -- creates a new item (and its zero-quantity stock entry).
  static Future<ItemCreateResponse> createItem(ItemCreateRequest request) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/items'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode == 200) {
      return ItemCreateResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// PUT /api/items/{item_id} -- updates an item's master data. Never touches current_qty.
  static Future<void> updateItem(int itemId, ItemCreateRequest request) async {
    final headers = await _authHeaders();
    final response = await http.put(
      Uri.parse('$baseUrl/api/items/$itemId'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// DELETE /api/items/{item_id} -- deletes an item. Server rejects (400) if it has any transaction history.
  static Future<void> deleteItem(int itemId) async {
    final headers = await _authHeaders();
    final response = await http.delete(Uri.parse('$baseUrl/api/items/$itemId'), headers: headers);

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// GET /api/items/{item_id} -- lightweight single-item fetch (vs. the full
  /// valuation list) used to refresh the edit-item form with current values.
  static Future<ItemDetailResponse> getItem(int itemId) async {
    final headers = await _authHeaders();
    final response = await http.get(Uri.parse('$baseUrl/api/items/$itemId'), headers: headers);

    if (response.statusCode == 200) {
      return ItemDetailResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// GET /api/transactions/item/{item_id} -- this item's transaction history, newest first.
  /// Used both for the history view and to decide whether Delete is allowed.
  static Future<List<TransactionHistoryItem>> getItemHistory(int itemId) async {
    final headers = await _authHeaders();
    final response = await http.get(Uri.parse('$baseUrl/api/transactions/item/$itemId'), headers: headers);

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.map((e) => TransactionHistoryItem.fromJson(e as Map<String, dynamic>)).toList();
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// GET /api/stock/monthly-summary -- per-month, per-item stock movement, used by the trend chart screen.
  static Future<MonthlySummaryResponse> getMonthlySummary() async {
    final headers = await _authHeaders();
    final response = await http.get(Uri.parse('$baseUrl/api/stock/monthly-summary'), headers: headers);

    if (response.statusCode == 200) {
      return MonthlySummaryResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// POST /api/operators -- creates a new operator account. Admin only.
  static Future<void> createOperator(OperatorCreateRequest request) async {
    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/api/operators'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// DELETE /api/operators/{operator_id} -- deletes an operator account. Admin only.
  static Future<void> deleteOperator(int operatorId) async {
    final headers = await _authHeaders();
    final response = await http.delete(Uri.parse('$baseUrl/api/operators/$operatorId'), headers: headers);

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// GET /api/stock/global-history -- full stock transaction log across all items, newest first.
  static Future<List<GlobalLogResponse>> getGlobalHistory() async {
    final headers = await _authHeaders();
    final response = await http.get(Uri.parse('$baseUrl/api/stock/global-history'), headers: headers);

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.map((e) => GlobalLogResponse.fromJson(e as Map<String, dynamic>)).toList();
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// GET /api/settings/global -- the global exchange rate / adjustment factor. Admin only.
  static Future<GlobalSettingsResponse> getGlobalSettings() async {
    final headers = await _authHeaders();
    final response = await http.get(Uri.parse('$baseUrl/api/settings/global'), headers: headers);

    if (response.statusCode == 200) {
      return GlobalSettingsResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }

  /// PUT /api/settings/global -- updates the global exchange rate / adjustment factor. Admin only.
  static Future<void> updateGlobalSettings(GlobalSettingsUpdateRequest request) async {
    final headers = await _authHeaders();
    final response = await http.put(
      Uri.parse('$baseUrl/api/settings/global'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) {
      throw ApiException('登入已逾時，請重新登入。', statusCode: 401);
    }
    throw ApiException(_extractErrorDetail(response), statusCode: response.statusCode);
  }
}
