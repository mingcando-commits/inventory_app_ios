import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

/// Full stock transaction log across all items, newest first. Equivalent
/// of HomeActivity.kt's showGlobalHistoryDialog.
class GlobalHistoryScreen extends StatefulWidget {
  const GlobalHistoryScreen({super.key});

  @override
  State<GlobalHistoryScreen> createState() => _GlobalHistoryScreenState();
}

class _GlobalHistoryScreenState extends State<GlobalHistoryScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<GlobalLogResponse> _logs = [];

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
      final logs = await ApiService.getGlobalHistory();
      if (!mounted) return;
      setState(() {
        _logs = logs;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('時序交易查詢')),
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

    if (_logs.isEmpty) {
      return const Center(child: Text('目前資料庫尚無任何庫存進出交易紀錄。'));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _logs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) => _buildLogCard(_logs[i]),
      ),
    );
  }

  Widget _buildLogCard(GlobalLogResponse log) {
    final isIn = log.ioType == 'IN';
    final badgeColor = isIn ? const Color(0xFF1D9E75) : const Color(0xFFDC3545);
    final remark = (log.remark == null || log.remark!.trim().isEmpty) ? '無' : log.remark!;
    final operatorName = (log.operatorName == null || log.operatorName!.trim().isEmpty) ? '已刪除人員' : log.operatorName!;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: badgeColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                  child: Text(isIn ? '入庫' : '出庫', style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                Text('${log.transactionDate} ${log.transactionTime}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
            const SizedBox(height: 8),
            Text('${log.itemName} (ID: ${log.itemId})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('數量: 實動 ${log.transactionQty} 件 → 異動後庫存剩餘: ${log.postBalanceQty} 件', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 2),
            Text('異動人員: $operatorName', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 2),
            Text('備註: $remark', style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
