import 'package:flutter/material.dart';
import '../services/session_manager.dart';

/// Equivalent of HomeActivity.kt's showSortCriteriaDialog. Returns the
/// newly selected criteria string via Navigator.pop, or null if cancelled/
/// unchanged, so the caller can re-sort its already-loaded product list
/// without a network round-trip.
class SortPreferenceDialog extends StatefulWidget {
  final String currentCriteria;

  const SortPreferenceDialog({super.key, required this.currentCriteria});

  @override
  State<SortPreferenceDialog> createState() => _SortPreferenceDialogState();
}

class _SortPreferenceDialogState extends State<SortPreferenceDialog> {
  static const _options = [
    (value: 'NAME_ASC', label: '依商品名稱 (A → Z)'),
    (value: 'ID_ASC', label: '依建立時間 (舊到新)'),
    (value: 'ID_DESC', label: '依逆向建立時間 (最新排最前)'),
    (value: 'UPDATE_DESC', label: '依最新庫存異動時間 (最新置頂)'),
  ];

  late String _selected = widget.currentCriteria;

  Future<void> _select(String? value) async {
    if (value == null) return;
    setState(() => _selected = value);
    await SessionManager.setSortCriteria(value);
    if (mounted) Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('設定主頁商品庫存展示排序'),
      content: SizedBox(
        width: double.maxFinite,
        child: RadioGroup<String>(
          groupValue: _selected,
          onChanged: _select,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in _options)
                RadioListTile<String>(
                  title: Text(option.label, style: const TextStyle(fontSize: 14)),
                  value: option.value,
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
      ],
    );
  }
}
