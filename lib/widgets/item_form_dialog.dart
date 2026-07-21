import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

/// What happened when the dialog closed successfully -- tells the caller
/// which snackbar to show and that the list needs refreshing.
enum ItemFormResult { saved, deleted }

/// Equivalent of HomeActivity.kt's buildItemFormFields + showAddItemDialog +
/// showEditItemDialog combined -- one shared form for both creating and
/// editing an item, with a "刪除商品" action at the bottom in edit mode
/// (grayed out with an explanation if the item has any transaction history).
///
/// Pass [prefill] null for create mode. For edit mode, pass [prefill] and
/// [hasTransactions] (whether Delete should be allowed).
///
/// Pops with an [ItemFormResult] on success, or null if cancelled.
class ItemFormDialog extends StatefulWidget {
  final ItemDetailResponse? prefill;
  final bool hasTransactions;

  const ItemFormDialog({super.key, this.prefill, this.hasTransactions = false});

  bool get isEditMode => prefill != null;

  @override
  State<ItemFormDialog> createState() => _ItemFormDialogState();
}

class _ItemFormDialogState extends State<ItemFormDialog> {
  late final _nameController = TextEditingController(text: widget.prefill?.itemName ?? '');
  late final _priceController = TextEditingController(
    text: widget.prefill != null ? _trimZeros(widget.prefill!.usdPrice) : '',
  );
  late final _rateController = TextEditingController(
    text: widget.prefill?.exchangeRate != null ? _trimZeros(widget.prefill!.exchangeRate!) : '',
  );
  late final _taxController = TextEditingController(
    text: widget.prefill?.taxCoefficient != null ? _trimZeros(widget.prefill!.taxCoefficient!) : '',
  );

  // New items default to Accessories; editing keeps the item's actual category.
  late String _category = widget.prefill?.category ?? 'Accessories';

  bool _isSubmitting = false;

  static String _trimZeros(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _rateController.dispose();
    _taxController.dispose();
    super.dispose();
  }

  /// Blocking validation popup with a single OK button, matching the fix
  /// applied on the Android side: a silent no-op on invalid input is a bug,
  /// not acceptable UX.
  Future<void> _showValidationAlert(String message) {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final priceText = _priceController.text.trim();
    final price = double.tryParse(priceText);

    if (name.isEmpty) {
      await _showValidationAlert('請輸入商品名稱');
      return;
    }
    if (priceText.isEmpty || price == null) {
      await _showValidationAlert('請輸入採購幣別單價');
      return;
    }

    final rateText = _rateController.text.trim();
    final taxText = _taxController.text.trim();
    final rate = rateText.isEmpty ? null : double.tryParse(rateText);
    final tax = taxText.isEmpty ? null : double.tryParse(taxText);

    setState(() => _isSubmitting = true);

    final request = ItemCreateRequest(
      itemName: name,
      category: _category,
      usdPrice: price,
      exchangeRate: rate,
      taxCoefficient: tax,
    );

    try {
      if (widget.isEditMode) {
        await ApiService.updateItem(widget.prefill!.itemId, request);
      } else {
        await ApiService.createItem(request);
      }
      if (!mounted) return;
      Navigator.of(context).pop(ItemFormResult.saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      await _showValidationAlert(e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      await _showValidationAlert('無法連線到伺服器：$e');
    }
  }

  Future<void> _confirmAndDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除確認'),
        content: Text('您確定要刪除商品 [${widget.prefill!.itemName}] 嗎？此動作無法復原。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('確定刪除')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSubmitting = true);
    try {
      await ApiService.deleteItem(widget.prefill!.itemId);
      if (!mounted) return;
      Navigator.of(context).pop(ItemFormResult.deleted);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      await _showValidationAlert(e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      await _showValidationAlert('無法連線到伺服器：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(widget.isEditMode ? '更新商品資料: ${widget.prefill!.itemName}' : '建立全新商品主檔'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: _nameController, decoration: const InputDecoration(labelText: '商品名稱')),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Main', label: Text('Main')),
                ButtonSegment(value: 'Accessories', label: Text('Accessories')),
              ],
              selected: {_category},
              onSelectionChanged: (selection) => setState(() => _category = selection.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: '採購幣別單價'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rateController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: '匯率', hintText: '留空 = 使用全域匯率'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _taxController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: '調整 factor', hintText: '留空 = 使用全域 factor'),
            ),
            if (widget.isEditMode) ...[
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 8),
              _buildDeleteRow(colorScheme),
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
              : Text(widget.isEditMode ? '儲存變更' : '建立'),
        ),
      ],
    );
  }

  Widget _buildDeleteRow(ColorScheme colorScheme) {
    if (widget.hasTransactions) {
      return Center(
        child: Text(
          '刪除商品\n(已有交易紀錄，無法刪除)',
          textAlign: TextAlign.center,
          style: TextStyle(color: colorScheme.outline, fontSize: 13),
        ),
      );
    }
    return Center(
      child: TextButton.icon(
        onPressed: _isSubmitting ? null : _confirmAndDelete,
        icon: Icon(Icons.delete_outline, color: colorScheme.error),
        label: Text('刪除商品', style: TextStyle(color: colorScheme.error)),
      ),
    );
  }
}
