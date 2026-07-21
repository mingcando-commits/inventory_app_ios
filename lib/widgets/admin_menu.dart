import 'package:flutter/material.dart';

/// One row in the admin menu, returned when the user taps it.
enum AdminMenuAction {
  manageOperators,
  changePassword,
  sortPreference,
  globalHistory,
  stockChart,
  globalSettings,
  valuationReport,
  logout,
}

/// Equivalent of HomeActivity.kt's showAdminMenuDialog -- the gear-icon
/// menu. Admin-only rows are shown to everyone (matching the Android
/// version's behavior of showing a "(僅限管理員)" suffix rather than hiding
/// them outright) but the caller is responsible for checking [isAdmin]
/// before actually performing an admin-only action.
Future<AdminMenuAction?> showAdminMenu(BuildContext context, {required bool isAdmin}) {
  return showDialog<AdminMenuAction>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('系統後台管理中心'),
      children: [
        _MenuRow(Icons.people, '人員權限與名冊維護', isAdmin, AdminMenuAction.manageOperators),
        _MenuRow(Icons.lock_outline, '變更個人或人員密碼', true, AdminMenuAction.changePassword),
        _MenuRow(Icons.sort, '設定商品排序偏好', true, AdminMenuAction.sortPreference),
        _MenuRow(Icons.history, '時序交易查詢', true, AdminMenuAction.globalHistory),
        _MenuRow(Icons.bar_chart, '庫存趨勢圖表', isAdmin, AdminMenuAction.stockChart),
        _MenuRow(Icons.currency_exchange, '全域匯率及調整 factor 維護', isAdmin, AdminMenuAction.globalSettings),
        _MenuRow(Icons.assessment_outlined, '當前資產估值查詢', isAdmin, AdminMenuAction.valuationReport),
        const Divider(height: 1),
        _MenuRow(Icons.logout, '登出系統，安全退出', true, AdminMenuAction.logout),
      ],
    ),
  );
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool available;
  final AdminMenuAction action;

  const _MenuRow(this.icon, this.label, this.available, this.action);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SimpleDialogOption(
      onPressed: () => Navigator.of(context).pop(action),
      child: Row(
        children: [
          Icon(icon, size: 20, color: available ? colorScheme.primary : colorScheme.outline),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              available ? label : '$label (僅限管理員)',
              style: TextStyle(
                fontSize: 14,
                color: available ? colorScheme.onSurface : colorScheme.outline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
