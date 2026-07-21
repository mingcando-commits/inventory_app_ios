import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

/// Admin-only: view/edit the global exchange rate & adjustment factor used
/// by items without their own override. Equivalent of HomeActivity.kt's
/// showGlobalSettingsDialog. Handles fetching the current values itself,
/// so the caller just needs to show it.
class GlobalSettingsDialog extends StatefulWidget {
  const GlobalSettingsDialog({super.key});

  @override
  State<GlobalSettingsDialog> createState() => _GlobalSettingsDialogState();
}

class _GlobalSettingsDialogState extends State<GlobalSettingsDialog> {
  final _rateController = TextEditingController();
  final _taxController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _rateController.dispose();
    _taxController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final settings = await ApiService.getGlobalSettings();
      if (!mounted) return;
      setState(() {
        _rateController.text = settings.globalExchangeRate.toString();
        _taxController.text = settings.globalTaxCoefficient.toString();
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text('讀取全域參數失敗：${e.message}')));
    } catch (e) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text('無法連線到伺服器：$e')));
    }
  }

  Future<void> _submit() async {
    final rate = double.tryParse(_rateController.text.trim());
    final tax = double.tryParse(_taxController.text.trim());

    if (rate == null || tax == null) {
      setState(() => _errorText = '請輸入有效的數字！');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      await ApiService.updateGlobalSettings(GlobalSettingsUpdateRequest(globalExchangeRate: rate, globalTaxCoefficient: tax));
      if (!mounted) return;
      Navigator.of(context).pop(true);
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text('全域匯率及調整 factor 維護'),
      content: _isLoading
          ? const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()))
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '未設定個別匯率/factor 的商品，估值時將套用以下全域參數。',
                  style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _rateController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: '全域匯率'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _taxController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: '全域調整 factor'),
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 12),
                  Text(_errorText!, style: TextStyle(color: colorScheme.error, fontSize: 13)),
                ],
              ],
            ),
      actions: _isLoading
          ? null
          : [
              TextButton(onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(), child: const Text('取消')),
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('儲存'),
              ),
            ],
    );
  }
}
