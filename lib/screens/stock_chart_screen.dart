import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

const _categoryLabels = ['現有庫存', '入庫', '出庫'];

/// A fixed, distinct color palette assigned to products in a stable order,
/// shared between the legend and the chart stacks.
const _palette = [
  Color(0xFF378ADD),
  Color(0xFF1D9E75),
  Color(0xFFD85A30),
  Color(0xFF4A3AA7),
  Color(0xFFE87BA4),
  Color(0xFFC9A227),
  Color(0xFF2E86AB),
  Color(0xFF6B4226),
  Color(0xFF8E44AD),
  Color(0xFF16A085),
];

/// Formats a TWD amount in thousands with one decimal place, e.g. 35600.0 -> "35.6k".
String _formatMoneyK(double value) => '${(value / 1000).toStringAsFixed(1)}k';

/// Equivalent of StockChartActivity.kt -- monthly stock movement as a
/// grouped + stacked bar chart. Each month is a group of 3 bars (current
/// inventory, incoming, outgoing), each stacked by product. A toggle
/// switches between item counts and TWD value. Tapping any bar shows a
/// numeric, per-product breakdown at the top -- the whole bar is one
/// clickable unit, not individual segments.
class StockChartScreen extends StatefulWidget {
  const StockChartScreen({super.key});

  @override
  State<StockChartScreen> createState() => _StockChartScreenState();
}

class _StockChartScreenState extends State<StockChartScreen> {
  static const double _monthWidth = 190; // screen width per month group -- tune for bar thickness vs. months visible
  static const double _barWidth = 26;

  bool _isLoading = true;
  String? _errorMessage;
  MonthlySummaryResponse? _summary;
  Map<int, Color> _itemColors = {};

  bool _showValue = false; // false = item count, true = TWD value
  String? _detailTitle;
  List<({String name, Color color, String figure})> _detailChips = [];

  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final summary = await ApiService.getMonthlySummary();
      final colors = <int, Color>{};
      for (var i = 0; i < summary.items.length; i++) {
        colors[summary.items[i].itemId] = _palette[i % _palette.length];
      }
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _itemColors = colors;
        _isLoading = false;
      });
      // Default view: jump to the most recent months; the user scrolls left for history.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('庫存趨勢圖表')),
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

    final summary = _summary;
    if (summary == null || summary.months.isEmpty) {
      return const Center(child: Text('目前尚無足夠的交易紀錄可供繪製圖表。'));
    }

    return Column(
      children: [
        _buildToggleRow(),
        _buildDetailPanel(),
        _buildLegend(summary),
        Expanded(child: _buildChart(summary)),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('← 向左滑動查看更早月份', style: TextStyle(fontSize: 11, color: Colors.grey)),
        ),
      ],
    );
  }

  Widget _buildToggleRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(_showValue ? '顯示：金額 (TWD, 以千元 k 為單位)' : '顯示：件數', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const Spacer(),
          Switch(
            value: _showValue,
            onChanged: (value) => setState(() {
              _showValue = value;
              _detailTitle = null;
              _detailChips = [];
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailPanel() {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colorScheme.surfaceContainerLow, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _detailTitle ?? '點擊任一長條圖，查看詳細數字',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          if (_detailChips.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _detailChips.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final chip = _detailChips[i];
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      border: Border.all(color: colorScheme.outlineVariant),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Container(width: 8, height: 8, color: chip.color),
                            const SizedBox(width: 4),
                            Text(chip.name, style: const TextStyle(fontSize: 11)),
                          ],
                        ),
                        Text(chip.figure, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLegend(MonthlySummaryResponse summary) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: SizedBox(
        height: 24,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: summary.items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (context, i) {
            final item = summary.items[i];
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 9, height: 9, color: _itemColors[item.itemId]),
                const SizedBox(width: 4),
                Text(item.itemName, style: const TextStyle(fontSize: 11)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildChart(MonthlySummaryResponse summary) {
    final maxY = _computeMaxY(summary);

    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: _monthWidth * summary.months.length,
        child: Padding(
          padding: const EdgeInsets.only(right: 16, top: 8),
          child: BarChart(
            BarChartData(
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    getTitlesWidget: (value, meta) => Text(
                      _showValue ? _formatMoneyK(value) : value.toInt().toString(),
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= summary.months.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(summary.months[index], style: const TextStyle(fontSize: 11)),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(getTooltipItem: (group, groupIndex, rod, rodIndex) => null),
                touchCallback: (event, response) {
                  if (!event.isInterestedForInteractions) return;
                  final spot = response?.spot;
                  if (spot == null) return;
                  _showDetail(summary, spot.touchedBarGroupIndex, spot.touchedRodDataIndex);
                },
              ),
              barGroups: [
                for (var monthIndex = 0; monthIndex < summary.data.length; monthIndex++)
                  _buildGroup(summary, monthIndex),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _computeMaxY(MonthlySummaryResponse summary) {
    double max = 0;
    for (final month in summary.data) {
      for (final category in [0, 1, 2]) {
        double total = 0;
        for (final entry in month.items) {
          total += switch (category) {
            1 => _showValue ? entry.incomingValue : entry.incomingQty.toDouble(),
            2 => _showValue ? entry.outgoingValue : entry.outgoingQty.toDouble(),
            _ => _showValue ? entry.endingValue : entry.endingQty.toDouble(),
          };
        }
        if (total > max) max = total;
      }
    }
    return max <= 0 ? 10 : max * 1.15; // headroom above the tallest bar
  }

  BarChartGroupData _buildGroup(MonthlySummaryResponse summary, int monthIndex) {
    final monthData = summary.data[monthIndex];
    final byItemId = {for (final e in monthData.items) e.itemId: e};

    return BarChartGroupData(
      x: monthIndex,
      barsSpace: 6,
      barRods: [
        for (final category in [0, 1, 2]) _buildRod(summary, byItemId, category),
      ],
    );
  }

  BarChartRodData _buildRod(MonthlySummaryResponse summary, Map<int, MonthlySummaryItemEntry> byItemId, int category) {
    double cumulative = 0;
    final stackItems = <BarChartRodStackItem>[];

    for (final item in summary.items) {
      final entry = byItemId[item.itemId];
      if (entry == null) continue;
      final value = switch (category) {
        1 => _showValue ? entry.incomingValue : entry.incomingQty.toDouble(),
        2 => _showValue ? entry.outgoingValue : entry.outgoingQty.toDouble(),
        _ => _showValue ? entry.endingValue : entry.endingQty.toDouble(),
      };
      if (value <= 0) continue;
      final from = cumulative;
      cumulative += value;
      stackItems.add(BarChartRodStackItem(from, cumulative, _itemColors[item.itemId] ?? Colors.grey));
    }

    return BarChartRodData(
      toY: cumulative,
      width: _barWidth,
      rodStackItems: stackItems,
      borderRadius: BorderRadius.zero,
    );
  }

  void _showDetail(MonthlySummaryResponse summary, int monthIndex, int categoryIndex) {
    if (monthIndex < 0 || monthIndex >= summary.data.length) return;
    final monthData = summary.data[monthIndex];
    final byItemId = {for (final e in monthData.items) e.itemId: e};

    double total = 0;
    final chips = <({String name, Color color, String figure})>[];

    for (final item in summary.items) {
      final entry = byItemId[item.itemId];
      if (entry == null) continue;
      final qty = switch (categoryIndex) {
        1 => entry.incomingQty,
        2 => entry.outgoingQty,
        _ => entry.endingQty,
      };
      if (qty == 0) continue; // hide products with no activity/stock in this category

      final value = switch (categoryIndex) {
        1 => entry.incomingValue,
        2 => entry.outgoingValue,
        _ => entry.endingValue,
      };
      total += value;

      final figure = _showValue ? 'NT\$ ${_formatMoneyK(value)}' : '$qty 件';
      chips.add((name: item.itemName, color: _itemColors[item.itemId] ?? Colors.grey, figure: figure));
    }

    setState(() {
      final label = _categoryLabels[categoryIndex];
      _detailTitle = _showValue
          ? '${summary.months[monthIndex]}　$label NT\$ ${_formatMoneyK(total)}'
          : '${summary.months[monthIndex]}　$label';
      _detailChips = chips;
    });
  }
}
