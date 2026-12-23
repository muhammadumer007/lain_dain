import 'package:material_ui/material_ui.dart';

import '../models/ledger_transaction.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class TransactionCard extends StatelessWidget {
  const TransactionCard({
    super.key,
    required this.transaction,
    required this.reminderWindow,
    this.showCustomerName = true,
    this.onTap,
    this.onToggleReturned,
    this.onSnooze,
    this.onEdit,
    this.onDelete,
  });

  final LedgerTransaction transaction;
  final Duration reminderWindow;
  final bool showCustomerName;
  final VoidCallback? onTap;
  final VoidCallback? onToggleReturned;
  final VoidCallback? onSnooze;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final tx = transaction;
    final isGiven = tx.direction == EntryDirection.given;
    final isOverdue = tx.isOverdue;
    final isDueSoon = tx.isDueSoon(reminderWindow);

    final dirColor = tx.returned
        ? AppColors.settled
        : (isGiven ? AppColors.given : AppColors.taken);
    final dirBg = tx.returned
        ? AppColors.settledSoft
        : (isGiven ? AppColors.givenSoft : AppColors.takenSoft);

    final borderColor = isOverdue
        ? AppColors.overdue.withValues(alpha: 0.45)
        : (isDueSoon ? AppColors.warning.withValues(alpha: 0.45) : AppColors.border);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: isOverdue ? 1.3 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: Direction badge + Type badge + Quantity pill
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Badge(
                          label: tx.returned
                              ? 'Settled'
                              : (tx.hasSeedDirection
                                  ? tx.rawDirection!
                                  : tx.direction.badgeLabel),
                          color: dirColor,
                          bgColor: dirBg,
                          icon: tx.returned
                              ? Icons.check_circle_outline_rounded
                              : (isGiven
                                  ? Icons.call_made_rounded
                                  : Icons.call_received_rounded),
                        ),
                        _Badge(
                          label: tx.hasSeedType
                              ? tx.rawType!
                              : '${tx.type.shortLabel} • ${tx.type.urduLabel}',
                          color: tx.type == EntryType.exchange
                              ? AppColors.warning
                              : AppColors.textSecondary,
                          bgColor: tx.type == EntryType.exchange
                              ? AppColors.warningSoft
                              : AppColors.settledSoft,
                          icon: tx.type == EntryType.exchange
                              ? Icons.swap_horiz_rounded
                              : Icons.keyboard_return_rounded,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '${tx.quantity} pcs',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Main item & customer
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tx.glassModel.trim().isEmpty
                              ? 'Item Entry'
                              : tx.glassModel.trim(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: tx.returned
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                            decoration:
                                tx.returned ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (showCustomerName && tx.customerName.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  tx.customerName.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (onEdit != null || onDelete != null)
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onSelected: (value) {
                        if (value == 'edit') onEdit?.call();
                        if (value == 'delete') onDelete?.call();
                        if (value == 'snooze') onSnooze?.call();
                      },
                      itemBuilder: (_) => [
                        if (onEdit != null)
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 10),
                                Text('Edit Entry'),
                              ],
                            ),
                          ),
                        if (onSnooze != null && !tx.returned)
                          const PopupMenuItem(
                            value: 'snooze',
                            child: Row(
                              children: [
                                Icon(Icons.schedule_rounded, size: 18),
                                SizedBox(width: 10),
                                Text('Extend Deadline'),
                              ],
                            ),
                          ),
                        if (onDelete != null)
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.overdue,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Delete',
                                  style: TextStyle(color: AppColors.overdue),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
              if (tx.description.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  tx.description.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              // Meta row: deadline + givenAt + staff
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (tx.returned && tx.returnedAt != null)
                    _MetaItem(
                      icon: Icons.task_alt_rounded,
                      text: 'Done ${AppFormatters.formatDateTime(tx.returnedAt!)}',
                      color: AppColors.given,
                    )
                  else if (tx.deadline != null)
                    _MetaItem(
                      icon: isOverdue
                          ? Icons.warning_amber_rounded
                          : Icons.alarm_rounded,
                      text: AppFormatters.formatDeadlineStatus(tx.deadline!),
                      color: isOverdue
                          ? AppColors.overdue
                          : (isDueSoon
                              ? AppColors.warning
                              : AppColors.textSecondary),
                      bold: isOverdue || isDueSoon,
                    ),
                  _MetaItem(
                    icon: Icons.calendar_today_outlined,
                    text: AppFormatters.formatShortDate(tx.givenAt),
                    color: AppColors.textMuted,
                  ),
                  if (tx.createdBy.trim().isNotEmpty)
                    _MetaItem(
                      icon: Icons.badge_outlined,
                      text: tx.createdBy.trim(),
                      color: AppColors.textMuted,
                    ),
                ],
              ),
              if (onToggleReturned != null || (onSnooze != null && !tx.returned)) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onSnooze != null && !tx.returned)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onSnooze,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            foregroundColor: AppColors.textSecondary,
                          ),
                          icon: const Icon(Icons.snooze_rounded, size: 17),
                          label: const Text('Extend'),
                        ),
                      ),
                    if (onSnooze != null && !tx.returned && onToggleReturned != null)
                      const SizedBox(width: 8),
                    if (onToggleReturned != null)
                      Expanded(
                        child: tx.returned
                            ? OutlinedButton.icon(
                                onPressed: onToggleReturned,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                ),
                                icon: const Icon(Icons.undo_rounded, size: 17),
                                label: const Text('Reopen'),
                              )
                            : FilledButton.icon(
                                onPressed: onToggleReturned,
                                style: FilledButton.styleFrom(
                                  backgroundColor: isGiven
                                      ? AppColors.given
                                      : AppColors.taken,
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                ),
                                icon: const Icon(Icons.check_rounded, size: 17),
                                label: Text(
                                  tx.type == EntryType.exchange
                                      ? 'Mark Exchanged'
                                      : 'Mark Returned',
                                ),
                              ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
    required this.bgColor,
    required this.icon,
  });

  final String label;
  final Color color;
  final Color bgColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.text,
    required this.color,
    this.bold = false,
  });

  final IconData icon;
  final String text;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
