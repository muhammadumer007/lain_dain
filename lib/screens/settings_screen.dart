import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final LedgerController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _shopCtrl;
  late final TextEditingController _staffCtrl;
  late final TextEditingController _urlCtrl;

  late bool _autoSync;
  late int _reminderHours;

  bool _testing = false;
  bool _saving = false;
  String? _testMessage;
  bool _testSuccess = false;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    _shopCtrl = TextEditingController(text: c.shopName);
    _staffCtrl = TextEditingController(text: c.staffName);
    _urlCtrl = TextEditingController(text: c.apiBaseUrl);
    _autoSync = c.autoSync;
    _reminderHours = c.reminderHours;
  }

  @override
  void dispose() {
    _shopCtrl.dispose();
    _staffCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testMessage = null;
    });

    try {
      await widget.controller.testApiUrl(_urlCtrl.text);
      if (mounted) {
        setState(() {
          _testSuccess = true;
          _testMessage = 'Connected! Shop API responded successfully.';
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _testSuccess = false;
          _testMessage = e.message;
        });
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.controller.updateSettings(
        shopName: _shopCtrl.text,
        staffName: _staffCtrl.text,
        apiBaseUrl: _urlCtrl.text,
        autoSync: _autoSync,
        reminderHours: _reminderHours,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Shop & sync settings saved')),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    return Scaffold(
      appBar: AppBar(title: const Text('Shop & Sync Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Sync Status Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_done_outlined, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Multi-Phone Shared API',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Text(
                        'Last synced: ${AppFormatters.formatRelativeSync(c.lastSyncedAt)} • ${c.customers.length} customers, ${c.transactions.length} entries',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: c.isSyncing ? null : () => c.refreshAll(),
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const Text(
            'Shop Identity',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _shopCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Shop Name',
              hintText: 'e.g. Usman Glass House',
              prefixIcon: Icon(Icons.storefront_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _staffCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Your Name (This Phone)',
              hintText: 'e.g. Ali, Usman, Counter 2',
              helperText: 'Saved in every entry (createdBy) so staff know who handled it',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
          const SizedBox(height: 22),

          Row(
            children: [
              const Text(
                'Shared API Endpoint',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  _urlCtrl.text = ApiService.defaultBaseUrl;
                  setState(() => _testMessage = null);
                },
                child: const Text('Reset Default'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              labelText: 'MockAPI Base URL',
              hintText: ApiService.defaultBaseUrl,
              helperText: 'Use the exact same URL on every phone in your shop',
              prefixIcon: Icon(Icons.link_rounded),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _testing ? null : _testConnection,
            icon: _testing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi_tethering_rounded),
            label: const Text('Test Connection'),
          ),
          if (_testMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _testSuccess ? AppColors.givenSoft : AppColors.overdueSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _testMessage!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _testSuccess ? AppColors.given : AppColors.overdue,
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),

          const Text(
            'Sync & Reminders',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: _autoSync,
                  onChanged: (v) => setState(() => _autoSync = v),
                  title: const Text(
                    'Auto-sync every 30 seconds',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  subtitle: const Text(
                    'Keeps all shop phones up to date automatically',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Due-Soon Reminder Window',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Alert on Home & Reminders badge before deadline',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [2, 6, 12, 24].map((hours) {
                          final selected = _reminderHours == hours;
                          return ChoiceChip(
                            label: Text('${hours}h before'),
                            selected: selected,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setState(() => _reminderHours = hours),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            label: const Text('Save Settings'),
          ),
        ],
      ),
    );
  }
}
