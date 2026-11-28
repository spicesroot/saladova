import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';

class RbacAuditScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const RbacAuditScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<RbacAuditScreen> createState() => _RbacAuditScreenState();
}

class _RbacAuditScreenState extends State<RbacAuditScreen> {
  List<dynamic> _users = [];
  List<dynamic> _roles = [];
  List<dynamic> _auditLogs = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RbacAuditScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getAdminUsers(),
        api.getRoles(),
        api.getAuditLogs(),
      ]);
      if (!mounted) return;
      setState(() {
        _users = res[0] as List<dynamic>;
        _roles = res[1] as List<dynamic>;
        _auditLogs = res[2] as List<dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load access controls: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _openCreateAdminDialog() async {
    if (_roles.isEmpty) return;
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final staffRole = _roles.cast<Map<String, dynamic>>().firstWhere(
          (r) => (r['name'] ?? '').toString().toLowerCase() == 'staff',
          orElse: () => _roles.first as Map<String, dynamic>,
        );
    String selectedRoleId = (staffRole['id'] ?? '').toString();
    String? dialogError;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Register Admin / Staff Mobile User'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dialogError != null) ...[
                  Text(
                    dialogError!,
                    style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d+\s-]')),
                    LengthLimitingTextInputFormatter(14),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number (OTP Login)',
                    prefixText: '+91 ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedRoleId,
                  decoration: const InputDecoration(
                    labelText: 'Access Role',
                    border: OutlineInputBorder(),
                  ),
                  items: _roles.map<DropdownMenuItem<String>>((r) {
                    final roleMap = r as Map<String, dynamic>;
                    return DropdownMenuItem(
                      value: roleMap['id'].toString(),
                      child: Text(roleMap['name'].toString()),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedRoleId = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) {
                  setDialogState(
                    () => dialogError = 'Full Name and Mobile Number are required.',
                  );
                  return;
                }
                try {
                  await widget.session.apiClient.createAdminUser(
                    phone: phoneCtrl.text.trim(),
                    fullName: nameCtrl.text.trim(),
                    roleId: selectedRoleId,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } on AdminApiException catch (e) {
                  setDialogState(() => dialogError = e.message);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Register User'),
            ),
          ],
        ),
      ),
    );

    if (created == true) {
      await _load();
    }
  }

  Future<void> _toggleUserStatus(Map<String, dynamic> user) async {
    final currentlyActive = user['isActive'] == true;
    try {
      await widget.session.apiClient.updateAdminUserStatus(
        user['id'].toString(),
        !currentlyActive,
      );
      await _load();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _roles.isEmpty && _users.isEmpty) {
      return const AdminLoadingView(label: 'Loading Admin Access & Audit Logs...');
    }

    if (_errorMessage != null) {
      return AdminErrorBanner(message: _errorMessage!, onRetry: _load);
    }

    final currentUserId = widget.session.currentUser?.id;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Registered Admin & Staff Accounts (${_users.length})',
                style: AppTypography.heading3,
              ),
              ElevatedButton.icon(
                onPressed: _openCreateAdminDialog,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 17),
                label: const Text('Register Staff / Admin'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: AppColors.pureWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          if (_users.isEmpty)
            const AdminEmptyState(
              icon: Icons.manage_accounts_outlined,
              title: 'No Admin Users Found',
              subtitle: 'Register pre-authorised Owner/Admin or Staff numbers.',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Full Name')),
                  DataColumn(label: Text('Registered Phone')),
                  DataColumn(label: Text('Role')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Actions')),
                ],
                rows: _users.map<DataRow>((raw) {
                  final u = raw as Map<String, dynamic>;
                  final active = u['isActive'] == true;
                  final isSelf = u['id']?.toString() == currentUserId;
                  final roleName =
                      (u['canonicalRole'] ?? u['role']?['name'] ?? '').toString();

                  return DataRow(
                    cells: [
                      DataCell(
                        Text(
                          (u['fullName'] ?? '').toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      DataCell(Text((u['phone'] ?? 'Unassigned').toString())),
                      DataCell(SaladovaLavenderBadge(text: roleName)),
                      DataCell(
                        SaladovaNutritionBadge(text: active ? 'ACTIVE' : 'INACTIVE'),
                      ),
                      DataCell(
                        isSelf
                            ? const Text(
                                'Current Session',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              )
                            : OutlinedButton(
                                onPressed: () => _toggleUserStatus(u),
                                child: Text(active ? 'Deactivate' : 'Activate'),
                              ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: AppSpacing.space6),
          Text('Configured RBAC Roles (${_roles.length})', style: AppTypography.heading3),
          const SizedBox(height: AppSpacing.space3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Role Name')),
                DataColumn(label: Text('Description')),
                DataColumn(label: Text('Access Scope')),
              ],
              rows: _roles.map<DataRow>((raw) {
                final r = raw as Map<String, dynamic>;
                final name = (r['name'] ?? '').toString();
                final isOwner = name == 'Owner/Admin' || name == 'Super Admin';
                return DataRow(
                  cells: [
                    DataCell(
                      Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    DataCell(Text((r['description'] ?? '').toString())),
                    DataCell(
                      Text(
                        isOwner
                            ? 'FULL_OWNER_ACCESS (All Modules & Governance)'
                            : 'RESTRICTED_OPERATIONS (Dashboard, Orders, Customers View, Kitchen, Inventory, Delivery)',
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: AppSpacing.space6),
          Text(
            'Immutable System Audit Trail (${_auditLogs.length} events logged)',
            style: AppTypography.heading3,
          ),
          const SizedBox(height: AppSpacing.space3),
          if (_auditLogs.isEmpty)
            const AdminEmptyState(
              icon: Icons.history,
              title: 'No Audit Events Logged',
              subtitle: 'Administrative security and operational changes appear here.',
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _auditLogs.length,
              itemBuilder: (ctx, idx) {
                final log = _auditLogs[idx] as Map<String, dynamic>;
                return Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: AppColors.borderSubtle),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.history,
                      color: AppColors.brandPurple,
                      size: 20,
                    ),
                    title: Text(
                      '${log['action']} on ${log['resourceType']} #${log['resourceId'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Admin: ${log['adminUser']?['fullName'] ?? 'Admin'} (${log['adminUser']?['phone'] ?? ''}) | Time: ${log['createdAt']}',
                    ),
                    trailing: const Icon(
                      Icons.verified_user,
                      size: 16,
                      color: Colors.green,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
