import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/session_manager.dart';

/// Equivalent of HomeActivity.kt's showChangePasswordDialog +
/// sendChangePasswordRequest + executeChangePasswordApi combined.
///
/// Admins get a dropdown of all operators; a regular operator can only
/// change their own password. The old-password field is always shown
/// (server only actually verifies it for a self-change, but the UI asks
/// for it consistently either way, matching the Android version).
///
/// Returns `true` via Navigator.pop if the change succeeded AND it was the
/// caller's own password (so the parent screen knows to log out), `false`
/// if it succeeded for someone else's account, `null` if cancelled.
class ChangePasswordDialog extends StatefulWidget {
  final bool isAdmin;
  final String currentOperatorName;

  const ChangePasswordDialog({
    super.key,
    required this.isAdmin,
    required this.currentOperatorName,
  });

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();

  List<OperatorResponse> _operators = [];
  String? _selectedOperatorName;
  bool _isLoadingOperators = false;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedOperatorName = widget.currentOperatorName;
    if (widget.isAdmin) _loadOperators();
  }

  Future<void> _loadOperators() async {
    setState(() => _isLoadingOperators = true);
    try {
      final operators = await ApiService.getAllOperators();
      if (!mounted) return;
      setState(() {
        _operators = operators;
        // Admin may not appear in its own list depending on setup; ensure it's always selectable.
        if (_operators.every((o) => o.operatorName != 'Admin') && widget.currentOperatorName == 'Admin') {
          _operators = [OperatorResponse(operatorId: -1, operatorName: 'Admin', isAdmin: true), ..._operators];
        }
        _isLoadingOperators = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingOperators = false);
    }
  }

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final oldPassword = _oldPasswordController.text.trim();
    final newPassword = _newPasswordController.text.trim();

    if (oldPassword.isEmpty || newPassword.isEmpty) {
      setState(() => _errorText = '舊密碼與新密碼皆欄位不得為空！');
      return;
    }
    if (newPassword.length < 4) {
      setState(() => _errorText = '為了安全起見，新密碼長度請至少輸入 4 位數以上！');
      return;
    }

    final targetName = widget.isAdmin ? (_selectedOperatorName ?? widget.currentOperatorName) : widget.currentOperatorName;

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final targetId = await _resolveTargetOperatorId(targetName);
      if (targetId == -1) {
        setState(() {
          _isSubmitting = false;
          _errorText = '系統錯誤：找不到人員精準編號！';
        });
        return;
      }

      await ApiService.changePassword(
        targetId,
        PasswordChangeRequest(oldPassword: oldPassword, newPassword: newPassword),
      );

      if (!mounted) return;
      final changedOwnPassword = targetName == widget.currentOperatorName;
      Navigator.of(context).pop(changedOwnPassword);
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

  /// Mirrors HomeActivity.kt's sendChangePasswordRequest ID resolution.
  Future<int> _resolveTargetOperatorId(String targetName) async {
    if (!widget.isAdmin) {
      return SessionManager.getOperatorId();
    }
    final match = _operators.where((o) => o.operatorName == targetName);
    if (match.isNotEmpty) return match.first.operatorId;
    if (targetName == 'Admin' && widget.currentOperatorName == 'Admin') {
      return SessionManager.getOperatorId();
    }
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text('變更個人或人員密碼'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '安全防呆提示：\n為避免小螢幕按錯字母，密碼欄位已解除星號隱藏，將以明文顯示。',
              style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (widget.isAdmin) ...[
              const Text('請選擇要變更密碼的人員：', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              _isLoadingOperators
                  ? const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
                  : DropdownButtonFormField<String>(
                      initialValue: _selectedOperatorName,
                      items: _operators
                          .map((o) => DropdownMenuItem(value: o.operatorName, child: Text(o.operatorName)))
                          .toList(),
                      onChanged: (value) => setState(() => _selectedOperatorName = value),
                    ),
              const SizedBox(height: 16),
            ] else ...[
              Text('目前登入帳號：${widget.currentOperatorName} (普通操作員)', style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _oldPasswordController,
              decoration: const InputDecoration(labelText: '舊密碼', hintText: '請輸入原來的舊密碼'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newPasswordController,
              decoration: const InputDecoration(labelText: '新密碼', hintText: '請輸入要變更的新密碼'),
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
              : const Text('確定變更'),
        ),
      ],
    );
  }
}
