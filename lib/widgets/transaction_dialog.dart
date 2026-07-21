import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

/// Equivalent of HomeActivity.kt's showTransactionDialog -- stock in/out
/// for a single product, with a client-side guard against over-drawing
/// stock (mirrors the server-side check, but avoids a wasted round trip).
///
/// Pops via Navigator with:
///   'transacted' -- a transaction was submitted successfully
///   'edit'       -- the user tapped "⋯" and wants to edit/delete this item
///   null         -- cancelled
class TransactionDialog extends StatefulWidget {
  final Product product;
  final bool isAdmin;

  const TransactionDialog({super.key, required this.product, required this.isAdmin});

  @override
  State<TransactionDialog> createState() => _TransactionDialogState();
}

class _TransactionDialogState extends State<TransactionDialog> {
  String _ioType = 'IN';
  final _qtyController = TextEditingController();
  final _remarkController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _qtyController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final qty = int.tryParse(_qtyController.text.trim());

    if (qty == null || qty <= 0) {
      setState(() => _errorText = '請輸入大於零的有效數量！');
      return;
    }

    // Client-side guard: mirrors the server-side check but avoids a wasted round-trip.
    if (_ioType == 'OUT' && qty > widget.product.currentQty) {
      _showInsufficientStockDialog(qty);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      await ApiService.createTransaction(TransactionRequest(
        itemId: widget.product.itemId,
        ioType: _ioType,
        transactionQty: qty,
        remark: _remarkController.text.trim(),
      ));
      if (!mounted) return;
      Navigator.of(context).pop('transacted');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorText = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorText = '無法連線到伺服器：$e';
      });
    }
  }

  void _showInsufficientStockDialog(int qty) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('庫存餘額不足'),
        content: Text(
          '無法執行出貨！\n\n'
          '目前品項 [${widget.product.itemName}] 倉庫僅剩 ${widget.product.currentQty} 件，'
          '而您企圖出貨 $qty 件。\n\n請重新確認實體盤點數量！',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text('庫存異動調整: ${widget.product.itemName}')),
          if (widget.isAdmin)
            IconButton(
              icon: const Icon(Icons.more_horiz),
              tooltip: '編輯商品',
              onPressed: () => Navigator.of(context).pop('edit'),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '目前庫存: ${widget.product.currentQty} 件',
              style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'IN', label: Text('入庫'), icon: Icon(Icons.arrow_downward)),
                ButtonSegment(value: 'OUT', label: Text('出庫'), icon: Icon(Icons.arrow_upward)),
              ],
              selected: {_ioType},
              onSelectionChanged: (selection) => setState(() => _ioType = selection.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _qtyController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(labelText: '異動數量', hintText: '請輸入異動數量'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _remarkController,
              decoration: const InputDecoration(labelText: '備註說明', hintText: '請輸入備註說明'),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(_errorText!, style: TextStyle(color: colorScheme.error, fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('確定送出'),
        ),
      ],
    );
  }
}
