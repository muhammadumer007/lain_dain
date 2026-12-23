import 'package:material_ui/material_ui.dart';

import '../models/ledger_transaction.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/add_entry_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_card.dart';
import '../widgets/tx_actions.dart';
import 'customer_profile_screen.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key, required this.controller});

  final LedgerController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final overdue = c.overdueTransactions;
    final dueSoon = c.dueSoonTransactions;
    final upcoming = c.upcomingTransactions;
    final noDeadline = c.noDeadlineTransactions;
    final hasAny = overdue.isNotEmpty ||
        dueSoon.isNotEmpty ||
        upcoming.isNotEmpty ||
        noDeadline.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reminders & Alerts'),
        actions: [
          IconButton(
            tooltip: 'Sync reminders',
            onPressed: c.isSyncing ? null : () => c.refreshAll(),
            icon: const Icon(Icons.sync_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => c.refreshAll(),
        child: !hasAny
            ? ListView(
                children: const [
                  SizedBox(height: 60),
                  EmptyStateView(
                    icon: Icons.notifications_none_rounded,
                    title: 'No Pending Reminders',
                    subtitle:
                        'Everything has been returned or exchanged. New entries with deadlines will alert you here.',
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                children: [
                  // Reminder Lead-Time Info Bar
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
                        const Icon(
                          Icons.alarm_on_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Alert window: ${c.reminderHours}h before return deadline • ${overdue.length} overdue, ${dueSoon.length} due soon',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (overdue.isNotEmpty) ...[
                    _SectionHeader(
                      title: 'Overdue',
                      count: overdue.length,
                      color: AppColors.overdue,
                      icon: Icons.warning_amber_rounded,
                    ),
                    const SizedBox(height: 8),
                    ...overdue.map((tx) => _buildCard(context, c, tx)),
                    const SizedBox(height: 14),
                  ],

                  if (dueSoon.isNotEmpty) ...[
                    _SectionHeader(
                      title: 'Due Soon (Next ${c.reminderHours}h)',
                      count: dueSoon.length,
                      color: AppColors.warning,
                      icon: Icons.schedule_rounded,
                    ),
                    const SizedBox(height: 8),
                    ...dueSoon.map((tx) => _buildCard(context, c, tx)),
                    const SizedBox(height: 14),
                  ],

                  if (upcoming.isNotEmpty) ...[
                    _SectionHeader(
                      title: 'Upcoming Deadlines',
                      count: upcoming.length,
                      color: AppColors.primary,
                      icon: Icons.event_available_rounded,
                    ),
                    const SizedBox(height: 8),
                    ...upcoming.map((tx) => _buildCard(context, c, tx)),
                    const SizedBox(height: 14),
                  ],

                  if (noDeadline.isNotEmpty) ...[
                    _SectionHeader(
                      title: 'No Deadline Set',
                      count: noDeadline.length,
                      color: AppColors.textSecondary,
                      icon: Icons.all_inclusive_rounded,
                    ),
                    const SizedBox(height: 8),
                    ...noDeadline.map((tx) => _buildCard(context, c, tx)),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    LedgerController c,
    LedgerTransaction tx,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TransactionCard(
        transaction: tx,
        reminderWindow: c.reminderWindow,
        onTap: () {
          final customer = c.customerById(tx.customerId);
          if (customer == null) return;
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CustomerProfileScreen(
                controller: c,
                customerId: customer.id,
              ),
            ),
          );
        },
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
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.color,
    required this.icon,
  });

  final String title;
  final int count;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
