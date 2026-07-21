import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';

/// Admin-only: list operators with a delete action per non-admin account,
/// plus a "create new operator" FAB. Equivalent of HomeActivity.kt's
/// showOperatorManagementDialog + showCreateOperatorForm combined into one screen.
class OperatorManagementScreen extends StatefulWidget {
  const OperatorManagementScreen({super.key});

  @override
  State<OperatorManagementScreen> createState() => _OperatorManagementScreenState();
}

class _OperatorManagementScreenState extends State<OperatorManagementScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<OperatorResponse> _operators = [];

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
      final operators = await ApiService.getAllOperators();
      if (!mounted) return;
      setState(() {
        _operators = operators;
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

  Future<void> _confirmAndDelete(OperatorResponse operator) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除確認'),
        content: Text('您確定要將人員 [${operator.operatorName}] 從系統中徹底刪除嗎？'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('確定刪除')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ApiService.deleteOperator(operator.operatorId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('成功刪除人員: [${operator.operatorName}]')));
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('無法連線到伺服器：$e')));
    }
  }

  Future<void> _openCreateForm() async {
    final created = await showDialog<bool>(context: context, builder: (_) => const _CreateOperatorDialog());
    if (created == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('人員權限控制台')),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateForm,
        tooltip: '建立全新 Operator 人員帳號',
        child: const Icon(Icons.person_add),
      ),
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

    if (_operators.isEmpty) {
      return const Center(child: Text('目前系統無現有人員。'));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _operators.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final operator = _operators[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(child: Text(operator.operatorName.isNotEmpty ? operator.operatorName[0] : '?')),
              title: Text(operator.operatorName),
              subtitle: Text(operator.isAdmin ? 'Admin' : 'Operator'),
              trailing: operator.isAdmin
                  ? const Chip(label: Text('系統保護', style: TextStyle(fontSize: 11)))
                  : IconButton(
                      icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                      onPressed: () => _confirmAndDelete(operator),
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _CreateOperatorDialog extends StatefulWidget {
  const _CreateOperatorDialog();

  @override
  State<_CreateOperatorDialog> createState() => _CreateOperatorDialogState();
}

class _CreateOperatorDialogState extends State<_CreateOperatorDialog> {
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isAdmin = false;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final password = _passwordController.text.trim();

    if (name.isEmpty || password.isEmpty) {
      setState(() => _errorText = '請輸入登入帳號及密碼');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      await ApiService.createOperator(OperatorCreateRequest(operatorName: name, password: password, isAdmin: _isAdmin));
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
      title: const Text('建立人員帳號'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: _nameController, decoration: const InputDecoration(labelText: '登入帳號')),
          const SizedBox(height: 12),
          TextField(controller: _passwordController, decoration: const InputDecoration(labelText: '登入密碼')),
          CheckboxListTile(
            value: _isAdmin,
            onChanged: (value) => setState(() => _isAdmin = value ?? false),
            title: const Text('升級為管理員權限', style: TextStyle(fontSize: 14)),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 8),
            Text(_errorText!, style: TextStyle(color: colorScheme.error, fontSize: 13)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(), child: const Text('取消')),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('確定建立'),
        ),
      ],
    );
  }
}
