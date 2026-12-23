import 'package:material_ui/material_ui.dart';

import '../models/ledger_transaction.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_entry_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_card.dart';
import '../widgets/tx_actions.dart';
import 'customer_profile_screen.dart';

enum _HistoryStatus { all, pending, returned }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.controller});

  final LedgerController controller;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _HistoryStatus _status = _HistoryStatus.all;
  EntryDirection? _directionFilter;
  EntryType? _typeFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<LedgerTransaction> _filtered(LedgerController c) {
    final query = _searchCtrl.text.trim().toLowerCase();
    return c.transactions.where((tx) {
      if (_status == _HistoryStatus.pending && tx.returned) return false;
      if (_status == _HistoryStatus.returned && !tx.returned) return false;
      if (_directionFilter != null && tx.direction != _directionFilter) {
        return false;
      }
      if (_typeFilter != null && tx.type != _typeFilter) return false;

      if (query.isNotEmpty) {
        final match = tx.customerName.toLowerCase().contains(query) ||
            tx.glassModel.toLowerCase().contains(query) ||
            tx.description.toLowerCase().contains(query) ||
            tx.createdBy.toLowerCase().contains(query);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  Map<String, List<LedgerTransaction>> _groupByDay(List<LedgerTransaction> list) {
    final map = <String, List<LedgerTransaction>>{};
    for (final tx in list) {
      final label = AppFormatters.formatDayGroup(tx.givenAt);
      map.putIfAbsent(label, () => []).add(tx);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final items = _filtered(c);
    final grouped = _groupByDay(items);

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            tooltip: 'Sync history',
            onPressed: c.isSyncing ? null : () => c.refreshAll(),
            icon: const Icon(Icons.sync_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search model, customer, notes, staff...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _toggleChip(
                        'All',
                        _status == _HistoryStatus.all &&
                            _directionFilter == null &&
                            _typeFilter == null,
                        () => setState(() {
                          _status = _HistoryStatus.all;
                          _directionFilter = null;
                          _typeFilter = null;
                        }),
                      ),
                      const SizedBox(width: 8),
                      _toggleChip(
                        'Pending',
                        _status == _HistoryStatus.pending,
                        () => setState(() => _status =
                            _status == _HistoryStatus.pending
                                ? _HistoryStatus.all
                                : _HistoryStatus.pending),
                        color: AppColors.warning,
                        bg: AppColors.warningSoft,
                      ),
                      const SizedBox(width: 8),
                      _toggleChip(
                        'Settled',
                        _status == _HistoryStatus.returned,
                        () => setState(() => _status =
                            _status == _HistoryStatus.returned
                                ? _HistoryStatus.all
                                : _HistoryStatus.returned),
                        color: AppColors.settled,
                        bg: AppColors.settledSoft,
                      ),
                      const SizedBox(width: 8),
                      _toggleChip(
                        'Diya',
                        _directionFilter == EntryDirection.given,
                        () => setState(() => _directionFilter =
                            _directionFilter == EntryDirection.given
                                ? null
                                : EntryDirection.given),
                        color: AppColors.given,
                        bg: AppColors.givenSoft,
                      ),
                      const SizedBox(width: 8),
                      _toggleChip(
                        'Liya',
                        _directionFilter == EntryDirection.taken,
                        () => setState(() => _directionFilter =
                            _directionFilter == EntryDirection.taken
                                ? null
                                : EntryDirection.taken),
                        color: AppColors.taken,
                        bg: AppColors.takenSoft,
                      ),
                      const SizedBox(width: 8),
                      _toggleChip(
                        'Exchange',
                        _typeFilter == EntryType.exchange,
                        () => setState(() => _typeFilter =
                            _typeFilter == EntryType.exchange
                                ? null
                                : EntryType.exchange),
                        color: AppColors.warning,
                        bg: AppColors.warningSoft,
                      ),
                      const SizedBox(width: 8),
                      _toggleChip(
                        'Return',
                        _typeFilter == EntryType.returnItem,
                        () => setState(() => _typeFilter =
                            _typeFilter == EntryType.returnItem
                                ? null
                                : EntryType.returnItem),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => c.refreshAll(),
              child: items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 60),
                        EmptyStateView(
                          icon: Icons.history_rounded,
                          title: 'No History Found',
                          subtitle:
                              'Adjust your search or filters to view past shop entries.',
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                      children: [
                        for (final entry in grouped.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8, top: 6),
                            child: Row(
                              children: [
                                Text(
                                  entry.key,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${entry.value.length} entries',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...entry.value.map(
                            (tx) => Padding(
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
                                onToggleReturned: () =>
                                    toggleTransactionReturnedWithFeedback(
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
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleChip(
    String label,
    bool selected,
    VoidCallback onTap, {
    Color color = AppColors.primary,
    Color bg = AppColors.primarySoft,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      selectedColor: bg,
      side: BorderSide(color: selected ? color : AppColors.border),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? color : AppColors.textSecondary,
      ),
    );
  }
}
