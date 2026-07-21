import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/session_manager.dart';

String _formatMoneyK(double value) => '${(value / 1000).toStringAsFixed(1)}k';
String _formatPlain(double value) => value.toStringAsFixed(2);

/// Admin-only detailed asset valuation report: current stock listed by
/// category (Main first, then Accessories), sorted within each category
/// using the same "主頁商品庫存展示排序" preference as the home screen, with
/// a subtotal per category and a grand total at the end. Equivalent of
/// ValuationReportActivity.kt.
class ValuationReportScreen extends StatefulWidget {
  const ValuationReportScreen({super.key});

  @override
  State<ValuationReportScreen> createState() => _ValuationReportScreenState();
}

class _ValuationReportScreenState extends State<ValuationReportScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Product> _details = [];
  String _sortCriteria = 'ID_ASC';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final sortCriteria = await SessionManager.getSortCriteria();
      final result = await ApiService.getStockValuation();
      if (!mounted) return;
      setState(() {
        _sortCriteria = sortCriteria;
        _details = result.details;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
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
  List<Product> _sortItems(List<Product> items) {
    final sorted = [...items];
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('當前資產估值查詢')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: const Text('重試')),
            ],
          ),
        ),
      );
    }

    if (_details.isEmpty) {
      return const Center(child: Text('目前尚無任何商品資料。'));
    }

    final sections = <Widget>[];
    double grandTotal = 0;

    // Main first, then Accessories -- matches the category CHECK constraint's only two values.
    for (final category in ['Main', 'Accessories']) {
      final itemsInCategory = _sortItems(_details.where((p) => p.category == category).toList());
      if (itemsInCategory.isEmpty) continue;

      sections.add(_sectionHeader(category == 'Main' ? 'Main 主商品' : 'Accessories 配件'));

      double categoryTotal = 0;
      for (final item in itemsInCategory) {
        final twdAmount = asDoubleOrNull(item.twdAmount) ?? 0.0;
        categoryTotal += twdAmount;
        sections.add(_buildItemCard(item, twdAmount));
      }
      grandTotal += categoryTotal;

      sections.add(_totalRow(category == 'Main' ? 'Main 小計' : 'Accessories 小計', categoryTotal, isGrandTotal: false));
    }

    sections.add(_totalRow('總計 Total', grandTotal, isGrandTotal: true));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: sections),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildItemCard(Product item, double twdAmount) {
    final usdPrice = asDoubleOrNull(item.usdPrice) ?? 0.0;
    final rateUsed = item.exchangeRateUsed ?? 0.0;
    final taxUsed = item.taxCoefficientUsed ?? 0.0;
    final unitPriceTwd = item.unitPriceTwd ?? 0.0;
    final isGlobalRate = item.isGlobalRate ?? false;
    final isGlobalTax = item.isGlobalTax ?? false;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.itemName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            _detailRow('庫存數量: ${item.currentQty} 件', '採購幣別單價: \$${_formatPlain(usdPrice)}'),
            const SizedBox(height: 2),
            _detailRow(
              '使用匯率: ${_formatPlain(rateUsed)}${isGlobalRate ? " (全域)" : ""}',
              '使用 factor: ${_formatPlain(taxUsed)}${isGlobalTax ? " (全域)" : ""}',
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text('本幣單價: NT\$ ${_formatPlain(unitPriceTwd)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ),
                Text('庫存金額: NT\$ ${_formatMoneyK(twdAmount)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String left, String right) {
    return Row(
      children: [
        Expanded(child: Text(left, style: const TextStyle(fontSize: 11, color: Colors.grey))),
        Expanded(child: Text(right, style: const TextStyle(fontSize: 11, color: Colors.grey))),
      ],
    );
  }

  Widget _totalRow(String label, double amount, {required bool isGrandTotal}) {
    return Builder(
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        final background = isGrandTotal ? colorScheme.primary : colorScheme.surfaceContainerHighest;
        final foreground = isGrandTotal ? colorScheme.onPrimary : colorScheme.onSurface;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(8)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(color: foreground, fontWeight: FontWeight.bold, fontSize: isGrandTotal ? 15 : 13)),
              Text('NT\$ ${_formatMoneyK(amount)}', style: TextStyle(color: foreground, fontWeight: FontWeight.bold, fontSize: isGrandTotal ? 15 : 13)),
            ],
          ),
        );
      },
    );
  }
}
