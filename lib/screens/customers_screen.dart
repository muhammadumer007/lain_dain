import 'package:material_ui/material_ui.dart';

import '../models/customer.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/add_customer_sheet.dart';
import '../widgets/customer_avatar.dart';
import '../widgets/empty_state.dart';
import 'customer_profile_screen.dart';

enum _CustomerFilter { all, lena, dena, overdue, settled }

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key, required this.controller});

  final LedgerController controller;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _CustomerFilter _filter = _CustomerFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Customer> _filtered(LedgerController c) {
    final query = _searchCtrl.text.trim().toLowerCase();
    return c.customers.where((customer) {
      if (query.isNotEmpty) {
        final match = customer.name.toLowerCase().contains(query) ||
            customer.phone.toLowerCase().contains(query) ||
            customer.shopName.toLowerCase().contains(query);
        if (!match) return false;
      }

      final bal = c.balanceForCustomer(customer.id);
      switch (_filter) {
        case _CustomerFilter.all:
          return true;
        case _CustomerFilter.lena:
          return bal.givenPendingQty > 0;
        case _CustomerFilter.dena:
          return bal.takenPendingQty > 0;
        case _CustomerFilter.overdue:
          return bal.overdueCount > 0;
        case _CustomerFilter.settled:
          return bal.isSettled;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final list = _filtered(c);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        actions: [
          IconButton(
            tooltip: 'Sync customers',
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
                    hintText: 'Search name, phone, or shop...',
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
                      _chip('All (${c.customers.length})', _CustomerFilter.all),
                      const SizedBox(width: 8),
                      _chip('Hum Mangty (Lena)', _CustomerFilter.lena,
                          color: AppColors.given, bg: AppColors.givenSoft),
                      const SizedBox(width: 8),
                      _chip('Wo Mangta (Dena)', _CustomerFilter.dena,
                          color: AppColors.taken, bg: AppColors.takenSoft),
                      const SizedBox(width: 8),
                      _chip('Overdue', _CustomerFilter.overdue,
                          color: AppColors.overdue, bg: AppColors.overdueSoft),
                      const SizedBox(width: 8),
                      _chip('Settled', _CustomerFilter.settled),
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
              child: c.customers.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 48),
                        EmptyStateView(
                          icon: Icons.people_outline_rounded,
                          title: 'No Customers Yet',
                          subtitle:
                              'Create a customer profile to track what they took or gave for return/exchange.',
                          actionLabel: 'Add Customer',
                          onAction: () => _addCustomer(c),
                        ),
                      ],
                    )
                  : list.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 48),
                            EmptyStateView(
                              icon: Icons.search_off_rounded,
                              title: 'No Matching Customers',
                              subtitle: 'Try a different name, phone, or filter.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, idx) {
                            final customer = list[idx];
                            final bal = c.balanceForCustomer(customer.id);
                            return _CustomerCard(
                              customer: customer,
                              givenQty: bal.givenPendingQty,
                              takenQty: bal.takenPendingQty,
                              overdueCount: bal.overdueCount,
                              activeCount: bal.activeCount,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => CustomerProfileScreen(
                                      controller: c,
                                      customerId: customer.id,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'customers_new_fab',
        onPressed: () => _addCustomer(c),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('New Customer'),
      ),
    );
  }

  Future<void> _addCustomer(LedgerController c) async {
    final created = await showAddCustomerSheet(context, controller: c);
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
  }

  Widget _chip(
    String label,
    _CustomerFilter filter, {
    Color color = AppColors.primary,
    Color bg = AppColors.primarySoft,
  }) {
    final selected = _filter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _filter = filter),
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

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.givenQty,
    required this.takenQty,
    required this.overdueCount,
    required this.activeCount,
    required this.onTap,
  });

  final Customer customer;
  final int givenQty;
  final int takenQty;
  final int overdueCount;
  final int activeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isSettled = activeCount == 0;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Stack(
                children: [
                  CustomerAvatar(name: customer.displayName, radius: 24),
                  if (overdueCount > 0)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: AppColors.overdue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (customer.shopName.trim().isNotEmpty)
                          customer.shopName.trim(),
                        if (customer.phone.trim().isNotEmpty)
                          customer.phone.trim(),
                      ].join(' • ').ifEmpty('No shop or phone added'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (givenQty > 0)
                          _BalancePill(
                            text: 'Lena: $givenQty pcs',
                            color: AppColors.given,
                            bg: AppColors.givenSoft,
                          ),
                        if (takenQty > 0)
                          _BalancePill(
                            text: 'Dena: $takenQty pcs',
                            color: AppColors.taken,
                            bg: AppColors.takenSoft,
                          ),
                        if (overdueCount > 0)
                          _BalancePill(
                            text: '$overdueCount Overdue',
                            color: AppColors.overdue,
                            bg: AppColors.overdueSoft,
                          ),
                        if (isSettled)
                          const _BalancePill(
                            text: 'Settled',
                            color: AppColors.settled,
                            bg: AppColors.settledSoft,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _BalancePill extends StatelessWidget {
  const _BalancePill({
    required this.text,
    required this.color,
    required this.bg,
  });

  final String text;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}
