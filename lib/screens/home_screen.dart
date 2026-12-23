import 'package:material_ui/material_ui.dart';

import '../models/ledger_transaction.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_customer_sheet.dart';
import '../widgets/add_entry_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_card.dart';
import '../widgets/tx_actions.dart';
import 'customer_profile_screen.dart';
import 'settings_screen.dart';

enum _HomeFilter { all, overdue, given, taken, exchange }

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onJumpToReminders,
    required this.onJumpToCustomers,
  });

  final LedgerController controller;
  final VoidCallback onJumpToReminders;
  final VoidCallback onJumpToCustomers;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _HomeFilter _filter = _HomeFilter.all;

  List<LedgerTransaction> _filteredActive(LedgerController c) {
    final active = c.activeTransactions;
    switch (_filter) {
      case _HomeFilter.all:
        return active;
      case _HomeFilter.overdue:
        return active.where((t) => t.isOverdue).toList();
      case _HomeFilter.given:
        return active.where((t) => t.direction == EntryDirection.given).toList();
      case _HomeFilter.taken:
        return active.where((t) => t.direction == EntryDirection.taken).toList();
      case _HomeFilter.exchange:
        return active.where((t) => t.type == EntryType.exchange).toList();
    }
  }

  void _openCustomerProfile(String customerId) {
    final customer = widget.controller.customerById(customerId);
    if (customer == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomerProfileScreen(
          controller: widget.controller,
          customerId: customer.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final overdueCount = c.overdueTransactions.length;
    final dueSoonCount = c.dueSoonTransactions.length;
    final items = _filteredActive(c);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.shopName),
            Text(
              'Staff: ${c.staffName} • ${AppFormatters.formatRelativeSync(c.lastSyncedAt)}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sync with shop phones',
            onPressed: c.isSyncing ? null : () => c.refreshAll(),
            icon: c.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
          ),
          IconButton(
            tooltip: 'Shop & Sync Settings',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(controller: c),
                ),
              );
            },
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: _buildBody(c, items, overdueCount, dueSoonCount),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'home_new_entry_fab',
        onPressed: () => showAddEntrySheet(context, controller: c),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Entry'),
      ),
    );
  }

  Widget _buildBody(
    LedgerController c,
    List<LedgerTransaction> items,
    int overdueCount,
    int dueSoonCount,
  ) {
    if (c.isLoading && !c.hasLoadedOnce) {
      return const Center(child: CircularProgressIndicator());
    }

    if (c.errorMessage != null && !c.hasLoadedOnce) {
      return EmptyStateView(
        icon: Icons.cloud_off_rounded,
        title: 'Cannot Connect to Shop API',
        subtitle: c.errorMessage!,
        actionLabel: 'Retry Sync',
        isError: true,
        onAction: () => c.refreshAll(showLoader: true),
      );
    }

    return RefreshIndicator(
      onRefresh: () => c.refreshAll(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          // Hero Summary Card
          _ShopBalanceHero(
            givenQty: c.totalGivenPendingQty,
            takenQty: c.totalTakenPendingQty,
            pendingCount: c.totalPendingCount,
            exchangeCount: c.totalPendingExchangeCount,
            customerCount: c.customers.length,
            onTapCustomers: widget.onJumpToCustomers,
          ),
          const SizedBox(height: 12),

          // Urgent Reminder Alert Banner
          if (overdueCount > 0 || dueSoonCount > 0) ...[
            _AlertBanner(
              overdueCount: overdueCount,
              dueSoonCount: dueSoonCount,
              onTap: widget.onJumpToReminders,
            ),
            const SizedBox(height: 12),
          ],

          // Quick Actions Row
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.call_made_rounded,
                  title: 'Diya (Lena)',
                  subtitle: 'Item gave out',
                  color: AppColors.given,
                  bgColor: AppColors.givenSoft,
                  onTap: () => showAddEntrySheet(
                    context,
                    controller: c,
                    initialDirection: EntryDirection.given,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.call_received_rounded,
                  title: 'Liya (Dena)',
                  subtitle: 'Item received',
                  color: AppColors.taken,
                  bgColor: AppColors.takenSoft,
                  onTap: () => showAddEntrySheet(
                    context,
                    controller: c,
                    initialDirection: EntryDirection.taken,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.person_add_alt_1_rounded,
                  title: 'Customer',
                  subtitle: 'Add profile',
                  color: AppColors.primary,
                  bgColor: AppColors.primarySoft,
                  onTap: () async {
                    final created = await showAddCustomerSheet(
                      context,
                      controller: c,
                    );
                    if (created != null && mounted) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CustomerProfileScreen(
                            controller: c,
                            customerId: created.id,
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Active Pending Header + Filter chips
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Active Pending Items',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${items.length} shown',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChipItem(
                  label: 'All (${c.activeTransactions.length})',
                  selected: _filter == _HomeFilter.all,
                  onTap: () => setState(() => _filter = _HomeFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Overdue ($overdueCount)',
                  selected: _filter == _HomeFilter.overdue,
                  selectedColor: AppColors.overdue,
                  selectedBg: AppColors.overdueSoft,
                  onTap: () => setState(() => _filter = _HomeFilter.overdue),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Diya • Lena',
                  selected: _filter == _HomeFilter.given,
                  selectedColor: AppColors.given,
                  selectedBg: AppColors.givenSoft,
                  onTap: () => setState(() => _filter = _HomeFilter.given),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Liya • Dena',
                  selected: _filter == _HomeFilter.taken,
                  selectedColor: AppColors.taken,
                  selectedBg: AppColors.takenSoft,
                  onTap: () => setState(() => _filter = _HomeFilter.taken),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: 'Exchange',
                  selected: _filter == _HomeFilter.exchange,
                  selectedColor: AppColors.warning,
                  selectedBg: AppColors.warningSoft,
                  onTap: () => setState(() => _filter = _HomeFilter.exchange),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (items.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 36,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No pending items here',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Tap "New Entry" when a customer takes or leaves stock.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                ],
              ),
            )
          else
            ...items.map(
              (tx) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TransactionCard(
                  transaction: tx,
                  reminderWindow: c.reminderWindow,
                  onTap: () => _openCustomerProfile(tx.customerId),
                  onToggleReturned: () => toggleTransactionReturnedWithFeedback(
                    context,
                    controller: c,
                    tx: tx,
                  ),
                  onSnooze: () => showExtendDeadlineSheet(
                    context,
                    controller: c,
                    tx: tx,
                  ),
                  onEdit: () => showAddEntrySheet(
                    context,
                    controller: c,
                    existing: tx,
                  ),
                  onDelete: () => confirmDeleteTransaction(
                    context,
                    controller: c,
                    tx: tx,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShopBalanceHero extends StatelessWidget {
  const _ShopBalanceHero({
    required this.givenQty,
    required this.takenQty,
    required this.pendingCount,
    required this.exchangeCount,
    required this.customerCount,
    required this.onTapCustomers,
  });

  final int givenQty;
  final int takenQty;
  final int pendingCount;
  final int exchangeCount;
  final int customerCount;
  final VoidCallback onTapCustomers;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Shop Pending Ledger',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onTapCustomers,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.people_outline, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '$customerCount Customers',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeroStatBox(
                  label: 'Hum Mangty Hain',
                  sublabel: 'Diya • Lena',
                  value: '$givenQty pcs',
                  icon: Icons.call_made_rounded,
                  tint: const Color(0xFF6EE7B7),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroStatBox(
                  label: 'Wo Mangta Hai',
                  sublabel: 'Liya • Dena',
                  value: '$takenQty pcs',
                  icon: Icons.call_received_rounded,
                  tint: const Color(0xFF93C5FD),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _MiniHeroPill(text: '$pendingCount pending entries'),
              _MiniHeroPill(text: '$exchangeCount exchange'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStatBox extends StatelessWidget {
  const _HeroStatBox({
    required this.label,
    required this.sublabel,
    required this.value,
    required this.icon,
    required this.tint,
  });

  final String label;
  final String sublabel;
  final String value;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: tint),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  sublabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tint,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniHeroPill extends StatelessWidget {
  const _MiniHeroPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({
    required this.overdueCount,
    required this.dueSoonCount,
    required this.onTap,
  });

  final int overdueCount;
  final int dueSoonCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasOverdue = overdueCount > 0;
    final fg = hasOverdue ? AppColors.overdue : AppColors.warning;
    final bg = hasOverdue ? AppColors.overdueSoft : AppColors.warningSoft;

    final parts = <String>[];
    if (overdueCount > 0) parts.add('$overdueCount overdue');
    if (dueSoonCount > 0) parts.add('$dueSoonCount due soon');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: fg.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(
              hasOverdue ? Icons.notifications_active_rounded : Icons.alarm_rounded,
              color: fg,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasOverdue ? 'Return Reminders Overdue' : 'Upcoming Reminders',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  Text(
                    '${parts.join(' • ')} — tap to review',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: fg),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor = AppColors.primary,
    this.selectedBg = AppColors.primarySoft,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color selectedBg;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: selectedBg,
      side: BorderSide(color: selected ? selectedColor : AppColors.border),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? selectedColor : AppColors.textSecondary,
      ),
    );
  }
}
