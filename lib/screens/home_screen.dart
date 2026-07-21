import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/session_manager.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_menu.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/global_settings_dialog.dart';
import '../widgets/item_form_dialog.dart';
import '../widgets/sort_preference_dialog.dart';
import '../widgets/transaction_dialog.dart';
import 'global_history_screen.dart';
import 'login_screen.dart';
import 'operator_management_screen.dart';
import 'stock_chart_screen.dart';
import 'valuation_report_screen.dart';

/// Equivalent of HomeActivity.kt (stage 3 of the port): stock list +
/// valuation total, transaction dialog, and the admin gear menu with
/// password-change and sort-preference fully implemented. The remaining
/// menu items (operator management, global history, chart, global
/// settings, valuation report) are stubbed for now and arrive in later
/// stages.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _operatorName;
  bool _isAdmin = false;
  String _sortCriteria = 'ID_ASC';

  bool _isLoading = true;
  String? _errorMessage;
  List<Product> _products = [];
  double _totalTwdAmount = 0;

  @override
  void initState() {
    super.initState();
    _loadSessionThenData();
  }

  Future<void> _loadSessionThenData() async {
    final name = await SessionManager.getOperatorName();
    final isAdmin = await SessionManager.getIsAdmin();
    final sortCriteria = await SessionManager.getSortCriteria();
    if (!mounted) return;
    setState(() {
      _operatorName = name;
      _isAdmin = isAdmin;
      _sortCriteria = sortCriteria;
    });
    await _loadStockData();
  }

  Future<void> _loadStockData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await ApiService.getStockValuation();
      if (!mounted) return;
      setState(() {
        _products = _sortProducts(result.details);
        _totalTwdAmount = result.totalTwdAmount;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _logout();
        return;
      }
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '無法連線到伺服器：$e';
        _isLoading = false;
      });
    }
  }

  /// Mirrors HomeActivity.kt's applySortingAndRenderWithList sort logic.
  List<Product> _sortProducts(List<Product> products) {
    final sorted = [...products];
    switch (_sortCriteria) {
      case 'NAME_ASC':
        sorted.sort((a, b) => a.itemName.toLowerCase().compareTo(b.itemName.toLowerCase()));
        break;
      case 'ID_DESC':
        sorted.sort((a, b) => b.itemId.compareTo(a.itemId));
        break;
      case 'UPDATE_DESC':
        sorted.sort((a, b) => _updateKey(b).compareTo(_updateKey(a)));
        break;
      case 'ID_ASC':
      default:
        sorted.sort((a, b) => a.itemId.compareTo(b.itemId));
    }
    return sorted;
  }

  String _updateKey(Product p) => '${p.lastUpdateDate ?? "1970-01-01"} ${p.lastUpdateTime ?? "00:00:00"}';

  /// Equivalent of HomeActivity.kt's performCleanExit.
  Future<void> _logout() async {
    await SessionManager.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  Future<void> _openTransactionDialog(Product product) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => TransactionDialog(product: product, isAdmin: _isAdmin),
    );
    if (!mounted) return;

    if (result == 'transacted') {
      _showSnack('交易成功！');
      await _loadStockData();
    } else if (result == 'edit') {
      await _openItemEditFlow(product);
    }
  }

  /// Equivalent of HomeActivity.kt's showItemEditMenuDialog -- fetches the
  /// transaction history (to decide whether Delete is allowed) and a fresh
  /// copy of the item's own data at the same time, rather than one after
  /// another, so the wait is however long the slower of the two takes.
  Future<void> _openItemEditFlow(Product product) async {
    final historyFuture = ApiService.getItemHistory(product.itemId);
    final freshItemFuture = ApiService.getItem(product.itemId);

    bool hasTransactions;
    ItemDetailResponse freshItem;

    try {
      final results = await Future.wait([historyFuture, freshItemFuture]);
      hasTransactions = (results[0] as List<TransactionHistoryItem>).isNotEmpty;
      freshItem = results[1] as ItemDetailResponse;
    } catch (e) {
      if (!mounted) return;
      _showSnack('讀取商品資料失敗：$e');
      return;
    }

    if (!mounted) return;
    final result = await showDialog<ItemFormResult>(
      context: context,
      builder: (_) => ItemFormDialog(prefill: freshItem, hasTransactions: hasTransactions),
    );
    if (!mounted || result == null) return;

    _showSnack(result == ItemFormResult.deleted ? '商品已刪除' : '商品已更新！');
    await _loadStockData();
  }

  Future<void> _openCreateItemDialog() async {
    final result = await showDialog<ItemFormResult>(
      context: context,
      builder: (_) => const ItemFormDialog(),
    );
    if (!mounted || result == null) return;

    _showSnack('商品建立成功！');
    await _loadStockData();
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAdminMenu() async {
    final action = await showAdminMenu(context, isAdmin: _isAdmin);
    if (action == null || !mounted) return;

    switch (action) {
      case AdminMenuAction.changePassword:
        await _openChangePasswordDialog();
        break;
      case AdminMenuAction.sortPreference:
        await _openSortPreferenceDialog();
        break;
      case AdminMenuAction.logout:
        await _logout();
        break;
      case AdminMenuAction.manageOperators:
        _guardAdminOnly(
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OperatorManagementScreen())),
        );
        break;
      case AdminMenuAction.globalHistory:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GlobalHistoryScreen())); // available to all roles, matching Android
        break;
      case AdminMenuAction.stockChart:
        _guardAdminOnly(() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StockChartScreen())));
        break;
      case AdminMenuAction.globalSettings:
        _guardAdminOnly(() => showDialog(context: context, builder: (_) => const GlobalSettingsDialog()));
        break;
      case AdminMenuAction.valuationReport:
        _guardAdminOnly(
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ValuationReportScreen())),
        );
        break;
    }
  }

  void _guardAdminOnly(VoidCallback action) {
    if (_isAdmin) {
      action();
    } else {
      _showSnack('此功能已鎖定，僅限管理員操作');
    }
  }

  Future<void> _openChangePasswordDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => ChangePasswordDialog(isAdmin: _isAdmin, currentOperatorName: _operatorName ?? ''),
    );
    if (!mounted || result == null) return;

    if (result) {
      // Changed our own password -- server-side sessions aren't invalidated
      // immediately, but forcing a fresh login matches the Android app's
      // behavior and avoids confusion about which password is now active.
      _showSnack('密碼已變更，請重新登入');
      await _logout();
    } else {
      _showSnack('密碼變更成功');
    }
  }

  Future<void> _openSortPreferenceDialog() async {
    final newCriteria = await showDialog<String>(
      context: context,
      builder: (_) => SortPreferenceDialog(currentCriteria: _sortCriteria),
    );
    if (newCriteria == null || !mounted) return;
    setState(() {
      _sortCriteria = newCriteria;
      _products = _sortProducts(_products);
    });
    _showSnack('排序偏好已記錄，系統將永久維持此設定！');
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final role = _isAdmin ? 'Admin' : 'Operator';

    return Scaffold(
      appBar: AppBar(
        title: Text('雲端雲倉進銷存管理系統\n${_operatorName ?? "..."} / $role', style: const TextStyle(fontSize: 13)),
        toolbarHeight: 68,
        actions: [
          IconButton(icon: const Icon(Icons.settings), tooltip: '系統後台管理中心', onPressed: _openAdminMenu),
        ],
      ),
      body: RefreshIndicator(onRefresh: _loadStockData, child: _buildBody(colorScheme)),
      floatingActionButton: _isAdmin
          ? FloatingActionButton(
              onPressed: _openCreateItemDialog,
              tooltip: '建立全新商品主檔',
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildBody(ColorScheme colorScheme) {
    if (_isLoading && _products.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _products.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(Icons.cloud_off, size: 48, color: colorScheme.error),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(_errorMessage!, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 16),
          Center(child: ElevatedButton(onPressed: _loadStockData, child: const Text('重試'))),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildTotalCard(colorScheme),
        const SizedBox(height: 8),
        if (_products.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(child: Text('目前尚無任何商品資料。')),
          )
        else
          for (final product in _products) _buildProductCard(product, colorScheme),
      ],
    );
  }

  Widget _buildTotalCard(ColorScheme colorScheme) {
    return Card(
      color: colorScheme.primary,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('總資產估值', style: TextStyle(color: colorScheme.onPrimary.withValues(alpha: 0.8), fontSize: 13)),
            const SizedBox(height: 6),
            Text(
              formatCurrency(_totalTwdAmount),
              style: TextStyle(color: colorScheme.onPrimary, fontSize: 26, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCard(Product product, ColorScheme colorScheme) {
    const lowStockThreshold = 5;
    final isLowStock = product.currentQty <= lowStockThreshold;
    final stockColor = isLowStock ? AppTheme.lowStockColor : AppTheme.okStockColor;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openTransactionDialog(product),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.itemName,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            product.category,
                            style: TextStyle(fontSize: 11, color: colorScheme.onSecondaryContainer),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '庫存: ${product.currentQty} 件',
                      style: TextStyle(color: stockColor, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(formatCurrency(product.twdAmount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Formats a TWD amount with thousands separators and 2 decimals, e.g.
/// 12345.6 -> "NT$ 12,345.60". Written by hand rather than pulling in the
/// `intl` package, to keep dependencies minimal for now.
String formatCurrency(double value) {
  final isNegative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final intPart = parts[0];
  final decPart = parts[1];

  final buffer = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buffer.write(',');
    buffer.write(intPart[i]);
  }

  return '${isNegative ? '-' : ''}NT\$ $buffer.$decPart';
}
