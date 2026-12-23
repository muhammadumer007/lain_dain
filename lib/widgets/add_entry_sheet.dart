import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/customer.dart';
import '../models/ledger_transaction.dart';
import '../services/api_service.dart';
import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'add_customer_sheet.dart';

Future<LedgerTransaction?> showAddEntrySheet(
  BuildContext context, {
  required LedgerController controller,
  Customer? preselectedCustomer,
  LedgerTransaction? existing,
  EntryDirection initialDirection = EntryDirection.given,
}) {
  return showModalBottomSheet<LedgerTransaction>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _AddEntrySheet(
      controller: controller,
      preselectedCustomer: preselectedCustomer,
      existing: existing,
      initialDirection: initialDirection,
    ),
  );
}

class _AddEntrySheet extends StatefulWidget {
  const _AddEntrySheet({
    required this.controller,
    this.preselectedCustomer,
    this.existing,
    required this.initialDirection,
  });

  final LedgerController controller;
  final Customer? preselectedCustomer;
  final LedgerTransaction? existing;
  final EntryDirection initialDirection;

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _modelCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _qtyCtrl;

  Customer? _selectedCustomer;
  late EntryDirection _direction;
  late EntryType _type;
  int _quantity = 1;
  DateTime? _deadline;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _modelCtrl = TextEditingController(text: e?.glassModel ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _direction = e?.direction ?? widget.initialDirection;
    _type = e?.type ?? EntryType.returnItem;
    _quantity = e?.quantity ?? 1;
    _qtyCtrl = TextEditingController(text: '$_quantity');
    _deadline = e?.deadline ?? DateTime.now().add(const Duration(hours: 6));

    if (widget.preselectedCustomer != null) {
      _selectedCustomer = widget.preselectedCustomer;
    } else if (e != null) {
      _selectedCustomer = widget.controller.customerById(e.customerId);
    } else if (widget.controller.customers.isNotEmpty) {
      _selectedCustomer = widget.controller.customers.first;
    }
  }

  @override
  void dispose() {
    _modelCtrl.dispose();
    _descCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _setQuantity(int value) {
    final next = value.clamp(1, 999999);
    setState(() {
      _quantity = next;
      _qtyCtrl.text = '$next';
      _qtyCtrl.selection = TextSelection.collapsed(offset: _qtyCtrl.text.length);
    });
  }

  Future<void> _pickCustomDeadline() async {
    final initial = _deadline ?? DateTime.now().add(const Duration(hours: 4));
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime.now()) ? DateTime.now() : initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return;

    setState(() {
      _deadline = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? 20,
        pickedTime?.minute ?? 0,
      );
    });
  }

  void _setQuickDeadline(Duration offset) {
    setState(() => _deadline = DateTime.now().add(offset));
  }

  void _setTodayEvening() {
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, 20, 0);
    if (target.isBefore(now)) {
      target = target.add(const Duration(days: 1));
    }
    setState(() => _deadline = target);
  }

  Future<void> _createCustomerInline() async {
    final created = await showAddCustomerSheet(
      context,
      controller: widget.controller,
    );
    if (created != null && mounted) {
      setState(() => _selectedCustomer = created);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsedQty = int.tryParse(_qtyCtrl.text.trim());
    if (parsedQty == null || parsedQty < 1) {
      setState(() => _error = 'Please enter a valid quantity (at least 1).');
      return;
    }
    _quantity = parsedQty.clamp(1, 999999);

    if (_selectedCustomer == null && !_isEdit) {
      setState(() => _error = 'Please select or create a customer first.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      LedgerTransaction saved;
      if (_isEdit) {
        final target = widget.existing!;
        saved = await widget.controller.editTransaction(
          target.copyWith(
            customerId: _selectedCustomer?.id ?? target.customerId,
            customerName: _selectedCustomer?.displayName ?? target.customerName,
            glassModel: _modelCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            quantity: _quantity,
            direction: _direction,
            type: _type,
            deadline: _deadline,
            clearDeadline: _deadline == null,
          ),
        );
      } else {
        saved = await widget.controller.addTransaction(
          customer: _selectedCustomer!,
          glassModel: _modelCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          quantity: _quantity,
          direction: _direction,
          type: _type,
          deadline: _deadline,
        );
      }
      if (mounted) Navigator.of(context).pop(saved);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _saving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Failed to save entry. Please try again.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final customers = widget.controller.customers;
    final recentModels = widget.controller.recentGlassModels;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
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
              Text(
                _isEdit ? 'Edit Entry' : 'New Lain Dain Entry',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Tagged as: ${widget.controller.staffName}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.overdueSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.overdue, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              // Direction selector: Diya (Hum mangty hain) vs Liya (Wo mangta hai)
              const Text(
                'Direction',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SelectTile(
                      selected: _direction == EntryDirection.given,
                      title: 'Diya (Lena)',
                      subtitle: 'Hum mangty hain',
                      icon: Icons.call_made_rounded,
                      activeColor: AppColors.given,
                      activeBg: AppColors.givenSoft,
                      onTap: () => setState(() => _direction = EntryDirection.given),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SelectTile(
                      selected: _direction == EntryDirection.taken,
                      title: 'Liya (Dena)',
                      subtitle: 'Wo mangta hai',
                      icon: Icons.call_received_rounded,
                      activeColor: AppColors.taken,
                      activeBg: AppColors.takenSoft,
                      onTap: () => setState(() => _direction = EntryDirection.taken),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Type selector: Return vs Exchange
              const Text(
                'Entry Type',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SelectTile(
                      selected: _type == EntryType.returnItem,
                      title: 'Return',
                      subtitle: 'Wapasi',
                      icon: Icons.keyboard_return_rounded,
                      activeColor: AppColors.primary,
                      activeBg: AppColors.primarySoft,
                      onTap: () => setState(() => _type = EntryType.returnItem),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SelectTile(
                      selected: _type == EntryType.exchange,
                      title: 'Exchange',
                      subtitle: 'Tabdeel',
                      icon: Icons.swap_horiz_rounded,
                      activeColor: AppColors.warning,
                      activeBg: AppColors.warningSoft,
                      onTap: () => setState(() => _type = EntryType.exchange),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Customer picker
              if (widget.preselectedCustomer == null) ...[
                Row(
                  children: [
                    const Text(
                      'Customer',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _createCustomerInline,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                      label: const Text('+ New'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: customers.any((c) => c.id == _selectedCustomer?.id)
                      ? _selectedCustomer?.id
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'Select customer',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  items: customers
                      .map(
                        (c) => DropdownMenuItem<String>(
                          value: c.id,
                          child: Text(
                            c.shopName.trim().isNotEmpty
                                ? '${c.displayName} (${c.shopName.trim()})'
                                : c.displayName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    setState(() {
                      _selectedCustomer =
                          id == null ? null : widget.controller.customerById(id);
                    });
                  },
                ),
                const SizedBox(height: 12),
              ] else ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.person_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.preselectedCustomer!.displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              // Glass model
              TextFormField(
                controller: _modelCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Item / Glass Model *',
                  hintText: 'e.g. iPhone 15 Pro Matte Glass',
                  prefixIcon: Icon(Icons.phone_android_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter item or glass model';
                  }
                  return null;
                },
              ),
              if (recentModels.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: recentModels.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final m = recentModels[idx];
                      return ActionChip(
                        label: Text(m, style: const TextStyle(fontSize: 12)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _modelCtrl.text = m),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),
              // Quantity stepper (manual input + +/- buttons)
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quantity (pcs)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Tap number to type manually',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Decrease quantity',
                          onPressed: _quantity > 1
                              ? () => _setQuantity(_quantity - 1)
                              : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        SizedBox(
                          width: 68,
                          child: TextField(
                            controller: _qtyCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 4,
                              ),
                              hintText: '0',
                            ),
                            onTap: () {
                              _qtyCtrl.selection = TextSelection(
                                baseOffset: 0,
                                extentOffset: _qtyCtrl.text.length,
                              );
                            },
                            onChanged: (value) {
                              final parsed = int.tryParse(value.trim());
                              setState(() {
                                _quantity = (parsed != null && parsed > 0)
                                    ? parsed.clamp(1, 999999)
                                    : 0;
                              });
                            },
                          ),
                        ),
                        IconButton(
                          tooltip: 'Increase quantity',
                          onPressed: () => _setQuantity(_quantity + 1),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Reminder deadline
              Row(
                children: [
                  const Text(
                    'Return Reminder',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  if (_deadline != null)
                    Text(
                      AppFormatters.formatDateTime(_deadline!),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.timer_outlined, size: 15),
                    label: const Text('+2 hrs'),
                    onPressed: () => _setQuickDeadline(const Duration(hours: 2)),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.nights_stay_outlined, size: 15),
                    label: const Text('Today 8 PM'),
                    onPressed: _setTodayEvening,
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.today_outlined, size: 15),
                    label: const Text('Tomorrow'),
                    onPressed: () => _setQuickDeadline(const Duration(days: 1)),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.calendar_month_outlined, size: 15),
                    label: const Text('Pick'),
                    onPressed: _pickCustomDeadline,
                  ),
                  if (_deadline != null)
                    ActionChip(
                      label: const Text('No deadline'),
                      onPressed: () => setState(() => _deadline = null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notes / Condition (Optional)',
                  hintText: 'e.g. Will return after checking fitting',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: _direction == EntryDirection.given
                      ? AppColors.given
                      : AppColors.taken,
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(
                  _isEdit
                      ? 'Update Entry'
                      : (_direction == EntryDirection.given
                          ? 'Save Diya Entry'
                          : 'Save Liya Entry'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectTile extends StatelessWidget {
  const _SelectTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.activeColor,
    required this.activeBg,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color activeColor;
  final Color activeBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? activeBg : AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? activeColor : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? activeColor : AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? activeColor : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: selected ? activeColor : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
