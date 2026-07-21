/// Mirrors Kotlin's `LoginResponse` in ApiService.kt.
/// Response body for POST /api/login.
class LoginResponse {
  final String accessToken;
  final String tokenType;
  final bool isAdmin;
  final int operatorId;

  LoginResponse({
    required this.accessToken,
    required this.tokenType,
    required this.isAdmin,
    required this.operatorId,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    return LoginResponse(
      accessToken: json['access_token'] as String,
      tokenType: json['token_type'] as String,
      isAdmin: json['is_admin'] as bool,
      operatorId: json['operator_id'] as int,
    );
  }
}

/// Parses a numeric field that the backend may send as a JSON number or,
/// occasionally, a numeric string -- mirrors the defensive `Any` typing
/// used for the same fields on the Kotlin side (ApiService.kt's Product).
double? asDoubleOrNull(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

/// Mirrors Kotlin's `Product` in ApiService.kt -- a stock item as returned
/// by GET /api/stock/valuation.
///
/// exchangeRate/taxCoefficient are the item's *raw* per-item override (null
/// if it uses the global fallback). exchangeRateUsed/taxCoefficientUsed are
/// the *resolved* values actually applied (item override, or the global
/// default). isGlobalRate/isGlobalTax indicate which of the two was used.
class Product {
  final int itemId;
  final String itemName;
  final String category;
  final int currentQty;
  final double usdPrice;
  final double twdAmount;
  final String? lastUpdateDate;
  final String? lastUpdateTime;
  final double? exchangeRate;
  final double? taxCoefficient;
  final double? exchangeRateUsed;
  final double? taxCoefficientUsed;
  final bool? isGlobalRate;
  final bool? isGlobalTax;
  final double? unitPriceTwd;

  Product({
    required this.itemId,
    required this.itemName,
    required this.category,
    required this.currentQty,
    required this.usdPrice,
    required this.twdAmount,
    this.lastUpdateDate,
    this.lastUpdateTime,
    this.exchangeRate,
    this.taxCoefficient,
    this.exchangeRateUsed,
    this.taxCoefficientUsed,
    this.isGlobalRate,
    this.isGlobalTax,
    this.unitPriceTwd,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      itemId: json['item_id'] as int,
      itemName: json['item_name'] as String,
      category: json['category'] as String,
      currentQty: json['current_qty'] as int,
      usdPrice: asDoubleOrNull(json['usd_price']) ?? 0.0,
      twdAmount: asDoubleOrNull(json['twd_amount']) ?? 0.0,
      lastUpdateDate: json['last_update_date'] as String?,
      lastUpdateTime: json['last_update_time'] as String?,
      exchangeRate: asDoubleOrNull(json['exchange_rate']),
      taxCoefficient: asDoubleOrNull(json['tax_coefficient']),
      exchangeRateUsed: asDoubleOrNull(json['exchange_rate_used']),
      taxCoefficientUsed: asDoubleOrNull(json['tax_coefficient_used']),
      isGlobalRate: json['is_global_rate'] as bool?,
      isGlobalTax: json['is_global_tax'] as bool?,
      unitPriceTwd: asDoubleOrNull(json['unit_price_twd']),
    );
  }
}

/// Response body for GET /api/stock/valuation.
class StockValuationResponse {
  final List<Product> details;
  final double totalTwdAmount;

  StockValuationResponse({required this.details, required this.totalTwdAmount});

  factory StockValuationResponse.fromJson(Map<String, dynamic> json) {
    return StockValuationResponse(
      details: (json['details'] as List<dynamic>)
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalTwdAmount: asDoubleOrNull(json['total_twd_amount']) ?? 0.0,
    );
  }
}

/// Mirrors Kotlin's `TransactionRequest` -- request body for POST /api/transactions.
class TransactionRequest {
  final int itemId;
  final String ioType; // "IN" or "OUT"
  final int transactionQty;
  final String remark;

  TransactionRequest({
    required this.itemId,
    required this.ioType,
    required this.transactionQty,
    required this.remark,
  });

  Map<String, dynamic> toJson() => {
        'item_id': itemId,
        'io_type': ioType,
        'transaction_qty': transactionQty,
        'remark': remark,
      };
}

/// Mirrors Kotlin's `TransactionResponse`.
class TransactionResponse {
  final String message;
  final int currentStock;

  TransactionResponse({required this.message, required this.currentStock});

  factory TransactionResponse.fromJson(Map<String, dynamic> json) {
    return TransactionResponse(
      message: json['message'] as String,
      currentStock: json['current_stock'] as int,
    );
  }
}

/// Mirrors Kotlin's `OperatorResponse` -- one entry in GET /api/operators.
class OperatorResponse {
  final int operatorId;
  final String operatorName;
  final bool isAdmin;

  OperatorResponse({required this.operatorId, required this.operatorName, required this.isAdmin});

  factory OperatorResponse.fromJson(Map<String, dynamic> json) {
    return OperatorResponse(
      operatorId: json['operator_id'] as int,
      operatorName: json['operator_name'] as String,
      isAdmin: json['is_admin'] as bool,
    );
  }
}

/// Mirrors Kotlin's `OperatorCreateRequest`.
class OperatorCreateRequest {
  final String operatorName;
  final String password;
  final bool isAdmin;

  OperatorCreateRequest({required this.operatorName, required this.password, this.isAdmin = false});

  Map<String, dynamic> toJson() => {
        'operator_name': operatorName,
        'password': password,
        'is_admin': isAdmin,
      };
}

/// Mirrors Kotlin's `GlobalLogResponse` -- one entry from GET /api/stock/global-history.
class GlobalLogResponse {
  final int tranId;
  final int itemId;
  final String itemName;
  final String ioType;
  final int transactionQty;
  final String transactionDate;
  final String transactionTime;
  final String? remark;
  final int postBalanceQty;
  final String? operatorName;

  GlobalLogResponse({
    required this.tranId,
    required this.itemId,
    required this.itemName,
    required this.ioType,
    required this.transactionQty,
    required this.transactionDate,
    required this.transactionTime,
    this.remark,
    required this.postBalanceQty,
    this.operatorName,
  });

  factory GlobalLogResponse.fromJson(Map<String, dynamic> json) {
    return GlobalLogResponse(
      tranId: json['tran_id'] as int,
      itemId: json['item_id'] as int,
      itemName: json['item_name'] as String,
      ioType: json['io_type'] as String,
      transactionQty: json['transaction_qty'] as int,
      transactionDate: json['transaction_date'] as String,
      transactionTime: json['transaction_time'] as String,
      remark: json['remark'] as String?,
      postBalanceQty: json['post_balance_qty'] as int,
      operatorName: json['operator_name'] as String?,
    );
  }
}

/// Mirrors Kotlin's `GlobalSettingsResponse` -- the global exchange rate /
/// adjustment factor used by items that don't set their own.
class GlobalSettingsResponse {
  final double globalExchangeRate;
  final double globalTaxCoefficient;

  GlobalSettingsResponse({required this.globalExchangeRate, required this.globalTaxCoefficient});

  factory GlobalSettingsResponse.fromJson(Map<String, dynamic> json) {
    return GlobalSettingsResponse(
      globalExchangeRate: asDoubleOrNull(json['global_exchange_rate']) ?? 0.0,
      globalTaxCoefficient: asDoubleOrNull(json['global_tax_coefficient']) ?? 0.0,
    );
  }
}

class GlobalSettingsUpdateRequest {
  final double globalExchangeRate;
  final double globalTaxCoefficient;

  GlobalSettingsUpdateRequest({required this.globalExchangeRate, required this.globalTaxCoefficient});

  Map<String, dynamic> toJson() => {
        'global_exchange_rate': globalExchangeRate,
        'global_tax_coefficient': globalTaxCoefficient,
      };
}

/// Mirrors Kotlin's `PasswordChangeRequest`.
class PasswordChangeRequest {
  final String oldPassword; // required when a non-admin changes their own password
  final String newPassword;

  PasswordChangeRequest({required this.oldPassword, required this.newPassword});

  Map<String, dynamic> toJson() => {
        'old_password': oldPassword,
        'new_password': newPassword,
      };
}

/// Used for both creating and updating an item -- null rate/factor means
/// "use the global fallback". Mirrors Kotlin's ItemCreateRequest.
class ItemCreateRequest {
  final String itemName;
  final String category; // "Main" or "Accessories"
  final double usdPrice;
  final double? exchangeRate;
  final double? taxCoefficient;

  ItemCreateRequest({
    required this.itemName,
    required this.category,
    required this.usdPrice,
    this.exchangeRate,
    this.taxCoefficient,
  });

  Map<String, dynamic> toJson() => {
        'item_name': itemName,
        'category': category,
        'usd_price': usdPrice,
        'exchange_rate': exchangeRate,
        'tax_coefficient': taxCoefficient,
      };
}

/// Mirrors Kotlin's `ItemCreateResponse`.
class ItemCreateResponse {
  final String message;
  final int itemId;

  ItemCreateResponse({required this.message, required this.itemId});

  factory ItemCreateResponse.fromJson(Map<String, dynamic> json) {
    return ItemCreateResponse(message: json['message'] as String, itemId: json['item_id'] as int);
  }
}

/// Response for GET /api/items/{item_id} -- a lightweight single-item fetch
/// used to refresh the edit form with current values. Mirrors Kotlin's
/// ItemDetailResponse.
class ItemDetailResponse {
  final int itemId;
  final String itemName;
  final String category;
  final double usdPrice;
  final double? exchangeRate;
  final double? taxCoefficient;

  ItemDetailResponse({
    required this.itemId,
    required this.itemName,
    required this.category,
    required this.usdPrice,
    this.exchangeRate,
    this.taxCoefficient,
  });

  factory ItemDetailResponse.fromJson(Map<String, dynamic> json) {
    return ItemDetailResponse(
      itemId: json['item_id'] as int,
      itemName: json['item_name'] as String,
      category: json['category'] as String,
      usdPrice: asDoubleOrNull(json['usd_price']) ?? 0.0,
      exchangeRate: asDoubleOrNull(json['exchange_rate']),
      taxCoefficient: asDoubleOrNull(json['tax_coefficient']),
    );
  }
}

/// Mirrors Kotlin's `TransactionHistoryItem` -- one entry from
/// GET /api/transactions/item/{item_id}.
class TransactionHistoryItem {
  final String transactionDate;
  final String transactionTime;
  final String ioType; // "IN" or "OUT"
  final int qty; // sign already applied server-side (+ for IN, - for OUT)
  final int postBalanceQty;
  final String? remark;
  final String operatorName;

  TransactionHistoryItem({
    required this.transactionDate,
    required this.transactionTime,
    required this.ioType,
    required this.qty,
    required this.postBalanceQty,
    this.remark,
    required this.operatorName,
  });

  factory TransactionHistoryItem.fromJson(Map<String, dynamic> json) {
    return TransactionHistoryItem(
      transactionDate: json['transaction_date'] as String,
      transactionTime: json['transaction_time'] as String,
      ioType: json['io_type'] as String,
      qty: json['qty'] as int,
      postBalanceQty: json['post_balance_qty'] as int,
      remark: json['remark'] as String?,
      operatorName: json['operator_name'] as String,
    );
  }
}

/// Mirrors Kotlin's `MonthlySummaryItemInfo` -- fixed item order used for
/// stacking + coloring in the chart screen.
class MonthlySummaryItemInfo {
  final int itemId;
  final String itemName;
  final String category;

  MonthlySummaryItemInfo({required this.itemId, required this.itemName, required this.category});

  factory MonthlySummaryItemInfo.fromJson(Map<String, dynamic> json) {
    return MonthlySummaryItemInfo(
      itemId: json['item_id'] as int,
      itemName: json['item_name'] as String,
      category: json['category'] as String,
    );
  }
}

/// Mirrors Kotlin's `MonthlySummaryItemEntry` -- one item's activity within
/// a single month. endingQty/endingValue reflect the stock level at the end
/// of that month (carried forward from the prior month if no activity).
class MonthlySummaryItemEntry {
  final int itemId;
  final int incomingQty;
  final double incomingValue;
  final int outgoingQty;
  final double outgoingValue;
  final int endingQty;
  final double endingValue;

  MonthlySummaryItemEntry({
    required this.itemId,
    required this.incomingQty,
    required this.incomingValue,
    required this.outgoingQty,
    required this.outgoingValue,
    required this.endingQty,
    required this.endingValue,
  });

  factory MonthlySummaryItemEntry.fromJson(Map<String, dynamic> json) {
    return MonthlySummaryItemEntry(
      itemId: json['item_id'] as int,
      incomingQty: json['incoming_qty'] as int,
      incomingValue: asDoubleOrNull(json['incoming_value']) ?? 0.0,
      outgoingQty: json['outgoing_qty'] as int,
      outgoingValue: asDoubleOrNull(json['outgoing_value']) ?? 0.0,
      endingQty: json['ending_qty'] as int,
      endingValue: asDoubleOrNull(json['ending_value']) ?? 0.0,
    );
  }
}

class MonthlySummaryMonthData {
  final String month;
  final List<MonthlySummaryItemEntry> items;

  MonthlySummaryMonthData({required this.month, required this.items});

  factory MonthlySummaryMonthData.fromJson(Map<String, dynamic> json) {
    return MonthlySummaryMonthData(
      month: json['month'] as String,
      items: (json['items'] as List<dynamic>)
          .map((e) => MonthlySummaryItemEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Response body for GET /api/stock/monthly-summary.
class MonthlySummaryResponse {
  final List<String> months;
  final List<MonthlySummaryItemInfo> items;
  final List<MonthlySummaryMonthData> data;

  MonthlySummaryResponse({required this.months, required this.items, required this.data});

  factory MonthlySummaryResponse.fromJson(Map<String, dynamic> json) {
    return MonthlySummaryResponse(
      months: (json['months'] as List<dynamic>).cast<String>(),
      items: (json['items'] as List<dynamic>)
          .map((e) => MonthlySummaryItemInfo.fromJson(e as Map<String, dynamic>))
          .toList(),
      data: (json['data'] as List<dynamic>)
          .map((e) => MonthlySummaryMonthData.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
