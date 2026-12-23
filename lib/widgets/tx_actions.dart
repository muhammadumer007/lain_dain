import 'package:material_ui/material_ui.dart';

import '../models/ledger_transaction.dart';
import '../services/api_service.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

Future<void> toggleTransactionReturnedWithFeedback(
  BuildContext context, {
  required LedgerController controller,
  required LedgerTransaction tx,
}) async {
  final wasReturned = tx.returned;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final updated = await controller.toggleReturned(tx);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          wasReturned
              ? 'Reopened "${tx.glassModel}"'
              : 'Marked "${tx.glassModel}" as ${tx.type == EntryType.exchange ? 'exchanged' : 'returned'}',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            controller.toggleReturned(updated);
          },
        ),
      ),
    );
  } on ApiException catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(e.message),
        backgroundColor: AppColors.overdue,
      ),
    );
  }
}

Future<void> confirmDeleteTransaction(
  BuildContext context, {
  required LedgerController controller,
  required LedgerTransaction tx,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete Entry?'),
      content: Text(
        'Remove "${tx.glassModel}" (${tx.quantity} pcs) for ${tx.customerName}? This deletes it for all shop phones.',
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
  if (confirmed != true) return;

  try {
    await controller.removeTransaction(tx.id);
    messenger.showSnackBar(const SnackBar(content: Text('Entry deleted')));
  } on ApiException catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(e.message),
        backgroundColor: AppColors.overdue,
      ),
    );
  }
}

Future<void> showExtendDeadlineSheet(
  BuildContext context, {
  required LedgerController controller,
  required LedgerTransaction tx,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final now = DateTime.now();
  final tonight = DateTime(now.year, now.month, now.day, 20, 0);
  final eveningOption =
      tonight.isAfter(now) ? tonight : tonight.add(const Duration(days: 1));

  final selected = await showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Extend Return Deadline',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${tx.glassModel} • ${tx.customerName}',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            _SnoozeTile(
              icon: Icons.timer_outlined,
              label: 'In 2 hours',
              time: AppFormatters.formatDateTime(now.add(const Duration(hours: 2))),
              onTap: () => Navigator.of(ctx).pop(now.add(const Duration(hours: 2))),
            ),
            _SnoozeTile(
              icon: Icons.nights_stay_outlined,
              label: tonight.isAfter(now) ? 'Today 8:00 PM' : 'Tomorrow 8:00 PM',
              time: AppFormatters.formatDateTime(eveningOption),
              onTap: () => Navigator.of(ctx).pop(eveningOption),
            ),
            _SnoozeTile(
              icon: Icons.today_outlined,
              label: 'Tomorrow (same time)',
              time: AppFormatters.formatDateTime(now.add(const Duration(days: 1))),
              onTap: () => Navigator.of(ctx).pop(now.add(const Duration(days: 1))),
            ),
            _SnoozeTile(
              icon: Icons.date_range_outlined,
              label: 'In 3 days',
              time: AppFormatters.formatDateTime(now.add(const Duration(days: 3))),
              onTap: () => Navigator.of(ctx).pop(now.add(const Duration(days: 3))),
            ),
            _SnoozeTile(
              icon: Icons.calendar_month_outlined,
              label: 'Pick custom date & time',
              time: '',
              onTap: () async {
                final pickedDate = await showDatePicker(
                  context: ctx,
                  initialDate: now.add(const Duration(days: 1)),
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 365)),
                );
                if (pickedDate == null || !ctx.mounted) return;
                final pickedTime = await showTimePicker(
                  context: ctx,
                  initialTime: const TimeOfDay(hour: 18, minute: 0),
                );
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop(
                  DateTime(
                    pickedDate.year,
                    pickedDate.month,
                    pickedDate.day,
                    pickedTime?.hour ?? 18,
                    pickedTime?.minute ?? 0,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );

  if (selected == null) return;
  try {
    await controller.extendDeadline(tx, selected);
    messenger.showSnackBar(
      SnackBar(
        content: Text('Reminder moved to ${AppFormatters.formatDateTime(selected)}'),
      ),
    );
  } on ApiException catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(e.message),
        backgroundColor: AppColors.overdue,
      ),
    );
  }
}

class _SnoozeTile extends StatelessWidget {
  const _SnoozeTile({
    required this.icon,
    required this.label,
    required this.time,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: AppColors.primary),
      ),
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
      ),
      trailing: time.isEmpty
          ? const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted)
          : Text(
              time,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
    );
  }
}
