import 'package:material_ui/material_ui.dart';

import '../models/ledger_transaction.dart';
import '../services/api_service.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_customer_sheet.dart';
import '../widgets/add_entry_sheet.dart';
import '../widgets/customer_avatar.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_card.dart';
import '../widgets/tx_actions.dart';

enum _ProfileTab { active, all, settled }

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({
    super.key,
    required this.controller,
    required this.customerId,
  });

  final LedgerController controller;
  final String customerId;

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  _ProfileTab _tab = _ProfileTab.active;

  Future<void> _deleteCustomer() async {
    final c = widget.controller;
    final customer = c.customerById(widget.customerId);
    if (customer == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Customer?'),
        content: Text(
          'Remove "${customer.displayName}" from the shop customer list? Existing transaction history records stay in History.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.overdue),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await c.removeCustomer(customer.id);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.overdue),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final customer = c.customerById(widget.customerId);

        if (customer == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Customer Profile')),
            body: const EmptyStateView(
              icon: Icons.person_off_outlined,
              title: 'Customer Not Found',
              subtitle: 'This customer may have been removed on another phone.',
            ),
          );
        }

        final bal = c.balanceForCustomer(customer.id);
        final allEntries = c.transactionsForCustomer(customer.id);
        final visibleEntries = allEntries.where((t) {
          switch (_tab) {
            case _ProfileTab.active:
              return !t.returned;
            case _ProfileTab.settled:
              return t.returned;
            case _ProfileTab.all:
              return true;
          }
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(customer.displayName),
            actions: [
              IconButton(
                tooltip: 'Edit customer',
                onPressed: () => showAddCustomerSheet(
                  context,
                  controller: c,
                  existing: customer,
                ),
                icon: const Icon(Icons.edit_outlined),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'delete') _deleteCustomer();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, color: AppColors.overdue, size: 19),
                        SizedBox(width: 8),
                        Text(
                          'Delete Customer',
                          style: TextStyle(color: AppColors.overdue),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => c.refreshAll(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                // Profile Header Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomerAvatar(name: customer.displayName, radius: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                customer.displayName,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (customer.shopName.trim().isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.storefront_outlined,
                                      size: 14.5,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        customer.shopName.trim(),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (customer.phone.trim().isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.phone_outlined,
                                      size: 14.5,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      customer.phone.trim(),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (customer.notes.trim().isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    customer.notes.trim(),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Text(
                                'Customer since ${AppFormatters.formatShortDate(customer.createdAt)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Side-by-side Balance Cards: Hum Mangty Hain vs Wo Mangta Hai
                Row(
                  children: [
                    Expanded(
                      child: _LedgerBalanceCard(
                        title: 'Hum Mangty Hain',
                        subtitle: 'Diya • Lena Hai',
                        qty: bal.givenPendingQty,
                        icon: Icons.call_made_rounded,
                        color: AppColors.given,
                        bgColor: AppColors.givenSoft,
                        onAddTap: () => showAddEntrySheet(
                          context,
                          controller: c,
                          preselectedCustomer: customer,
                          initialDirection: EntryDirection.given,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _LedgerBalanceCard(
                        title: 'Wo Mangta Hai',
                        subtitle: 'Liya • Dena Hai',
                        qty: bal.takenPendingQty,
                        icon: Icons.call_received_rounded,
                        color: AppColors.taken,
                        bgColor: AppColors.takenSoft,
                        onAddTap: () => showAddEntrySheet(
                          context,
                          controller: c,
                          preselectedCustomer: customer,
                          initialDirection: EntryDirection.taken,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Net summary pill
                _NetStatusBanner(balance: bal),
                const SizedBox(height: 16),

                // Segmented Tabs
                SegmentedButton<_ProfileTab>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: _ProfileTab.active,
                      label: Text('Active (${bal.activeCount})'),
                    ),
                    ButtonSegment(
                      value: _ProfileTab.all,
                      label: Text('All (${allEntries.length})'),
                    ),
                    ButtonSegment(
                      value: _ProfileTab.settled,
                      label: Text('Done (${bal.returnedCount})'),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
                const SizedBox(height: 12),

                if (visibleEntries.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.receipt_long_outlined,
                          size: 36,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _tab == _ProfileTab.active
                              ? 'All clear — nothing pending'
                              : 'No entries in this tab',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Tap "+ New Entry" to record stock given or taken.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...visibleEntries.map(
                    (tx) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TransactionCard(
                        transaction: tx,
                        reminderWindow: c.reminderWindow,
                        showCustomerName: false,
                        onToggleReturned: () =>
                            toggleTransactionReturnedWithFeedback(
                          context,
                          controller: c,
                          tx: tx,
                        ),
                        onSnooze: tx.returned
                            ? null
                            : () => showExtendDeadlineSheet(
                                  context,
                                  controller: c,
                                  tx: tx,
                                ),
                        onEdit: () => showAddEntrySheet(
                          context,
                          controller: c,
                          preselectedCustomer: customer,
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
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'profile_new_entry_fab',
            onPressed: () => showAddEntrySheet(
              context,
              controller: c,
              preselectedCustomer: customer,
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('New Entry'),
          ),
        );
      },
    );
  }
}

class _LedgerBalanceCard extends StatelessWidget {
  const _LedgerBalanceCard({
    required this.title,
    required this.subtitle,
    required this.qty,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.onAddTap,
  });

  final String title;
  final String subtitle;
  final int qty;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$qty pcs',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.5,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: onAddTap,
              style: TextButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: color,
                padding: const EdgeInsets.symmetric(vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text(
                'Add',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NetStatusBanner extends StatelessWidget {
  const _NetStatusBanner({required this.balance});

  final CustomerBalance balance;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final Color bg;
    final IconData icon;
    final String text;

    if (balance.isSettled) {
      color = AppColors.settled;
      bg = AppColors.settledSoft;
      icon = Icons.verified_outlined;
      text = 'Hisab clear — no pending return or exchange items.';
    } else if (balance.netQty > 0) {
      color = AppColors.given;
      bg = AppColors.givenSoft;
      icon = Icons.trending_up_rounded;
      text = 'Net: Hum ${balance.netQty} pcs zyada mangty hain';
    } else if (balance.netQty < 0) {
      color = AppColors.taken;
      bg = AppColors.takenSoft;
      icon = Icons.trending_down_rounded;
      text = 'Net: Wo ${balance.netQty.abs()} pcs zyada mangta hai';
    } else {
      color = AppColors.warning;
      bg = AppColors.warningSoft;
      icon = Icons.balance_rounded;
      text = 'Net: Equal pcs pending on both sides (${balance.activeCount} open)';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          if (balance.overdueCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.overdue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${balance.overdueCount} overdue',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
