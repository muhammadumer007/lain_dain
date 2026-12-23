import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/customer.dart';
import '../models/ledger_transaction.dart';
import '../services/api_service.dart';
import '../services/shop_prefs.dart';

class LedgerController extends ChangeNotifier {
  LedgerController({
    required this._api,
    required this._prefs,
  });

  final ApiService _api;
  final ShopPrefs _prefs;

  Timer? _autoSyncTimer;
  bool _disposed = false;

  List<Customer> _customers = const [];
  List<LedgerTransaction> _transactions = const [];

  bool _isLoading = false;
  bool _isSyncing = false;
  bool _hasLoadedOnce = false;
  String? _errorMessage;
  DateTime? _lastSyncedAt;

  // -------------------- GETTERS --------------------

  List<Customer> get customers => _customers;
  List<LedgerTransaction> get transactions => _transactions;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  bool get hasLoadedOnce => _hasLoadedOnce;
  String? get errorMessage => _errorMessage;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  String get staffName => _prefs.staffName;
  String get shopName => _prefs.shopName;
  String get apiBaseUrl => _prefs.apiBaseUrl;
  bool get autoSync => _prefs.autoSync;
  int get reminderHours => _prefs.reminderHours;
  Duration get reminderWindow => Duration(hours: _prefs.reminderHours);

  List<LedgerTransaction> get activeTransactions =>
      _transactions.where((t) => !t.returned).toList();

  List<LedgerTransaction> get returnedTransactions =>
      _transactions.where((t) => t.returned).toList();

  List<LedgerTransaction> get overdueTransactions =>
      activeTransactions.where((t) => t.isOverdue).toList()
        ..sort(_byDeadlineAsc);

  List<LedgerTransaction> get dueSoonTransactions => activeTransactions
      .where((t) => t.isDueSoon(reminderWindow))
      .toList()
    ..sort(_byDeadlineAsc);

  List<LedgerTransaction> get upcomingTransactions => activeTransactions
      .where(
        (t) => t.deadline != null && !t.isOverdue && !t.isDueSoon(reminderWindow),
      )
      .toList()
    ..sort(_byDeadlineAsc);

  List<LedgerTransaction> get noDeadlineTransactions =>
      activeTransactions.where((t) => t.deadline == null).toList();

  int get urgentReminderCount =>
      overdueTransactions.length + dueSoonTransactions.length;

  /// Total pending pieces shop gave to customers (Hum mangty hain / Lena Hai)
  int get totalGivenPendingQty => activeTransactions
      .where((t) => t.direction == EntryDirection.given)
      .fold(0, (sum, t) => sum + t.quantity);

  /// Total pending pieces shop owes customers (Wo mangta hai / Dena Hai)
  int get totalTakenPendingQty => activeTransactions
      .where((t) => t.direction == EntryDirection.taken)
      .fold(0, (sum, t) => sum + t.quantity);

  int get totalPendingCount => activeTransactions.length;

  int get totalPendingExchangeCount =>
      activeTransactions.where((t) => t.type == EntryType.exchange).length;

  /// Recent glass models for quick autocomplete chips in Add Entry sheet.
  List<String> get recentGlassModels {
    final seen = <String>{};
    final result = <String>[];
    for (final tx in _transactions) {
      final model = tx.glassModel.trim();
      if (model.isEmpty) continue;
      final key = model.toLowerCase();
      if (seen.add(key)) {
        result.add(model);
        if (result.length >= 10) break;
      }
    }
    return result;
  }

  Customer? customerById(String id) {
    for (final c in _customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<LedgerTransaction> transactionsForCustomer(String customerId) {
    return _transactions.where((t) => t.customerId == customerId).toList();
  }

  CustomerBalance balanceForCustomer(String customerId) {
    int givenQty = 0;
    int takenQty = 0;
    int active = 0;
    int returned = 0;
    int overdue = 0;
    int exchangePending = 0;

    for (final tx in _transactions) {
      if (tx.customerId != customerId) continue;
      if (tx.returned) {
        returned++;
      } else {
        active++;
        if (tx.direction == EntryDirection.given) {
          givenQty += tx.quantity;
        } else {
          takenQty += tx.quantity;
        }
        if (tx.isOverdue) overdue++;
        if (tx.type == EntryType.exchange) exchangePending++;
      }
    }

    return CustomerBalance(
      givenPendingQty: givenQty,
      takenPendingQty: takenQty,
      activeCount: active,
      returnedCount: returned,
      overdueCount: overdue,
      exchangePendingCount: exchangePending,
    );
  }

  // -------------------- LIFECYCLE & SYNC --------------------

  Future<void> initialize() async {
    await refreshAll(showLoader: true);
    _configureAutoSync();
  }

  void _configureAutoSync() {
    _autoSyncTimer?.cancel();
    if (_prefs.autoSync) {
      _autoSyncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (!_isSyncing && !_isLoading) {
          refreshAll(showLoader: false, silentError: true);
        }
      });
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _autoSyncTimer?.cancel();
    super.dispose();
  }

  Future<bool> refreshAll({
    bool showLoader = false,
    bool silentError = false,
  }) async {
    if (_isSyncing) return false;

    if (showLoader && !_hasLoadedOnce) {
      _isLoading = true;
    } else {
      _isSyncing = true;
    }
    if (!silentError) {
      _errorMessage = null;
    }
    _notify();

    try {
      final results = await Future.wait([
        _api.fetchCustomers(),
        _api.fetchTransactions(),
      ]);

      final loadedCustomers = (results[0] as List<Customer>)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final loadedTransactions = (results[1] as List<LedgerTransaction>)
        ..sort((a, b) => b.givenAt.compareTo(a.givenAt));

      _customers = loadedCustomers;
      _transactions = loadedTransactions;
      _lastSyncedAt = DateTime.now();
      _hasLoadedOnce = true;
      _errorMessage = null;
      return true;
    } on ApiException catch (e) {
      if (!silentError || !_hasLoadedOnce) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!silentError || !_hasLoadedOnce) {
        _errorMessage = 'Could not sync with the shop server.';
      }
      return false;
    } finally {
      _isLoading = false;
      _isSyncing = false;
      _notify();
    }
  }

  // -------------------- CUSTOMER MUTATIONS --------------------

  Future<Customer> addCustomer({
    required String name,
    required String phone,
    required String shopName,
    required String notes,
  }) async {
    final draft = Customer(
      id: '',
      name: name,
      phone: phone,
      shopName: shopName,
      notes: notes,
      createdAt: DateTime.now(),
    );
    final created = await _api.createCustomer(draft);
    _customers = [created, ..._customers];
    _lastSyncedAt = DateTime.now();
    _notify();
    return created;
  }

  Future<Customer> editCustomer(Customer updated) async {
    final saved = await _api.updateCustomer(updated);
    _customers = _customers.map((c) => c.id == saved.id ? saved : c).toList();
    // Keep cached customerName in sync across displayed entries.
    _transactions = _transactions.map((t) {
      if (t.customerId == saved.id) {
        return t.copyWith(customerName: saved.name);
      }
      return t;
    }).toList();
    _lastSyncedAt = DateTime.now();
    _notify();
    return saved;
  }

  Future<void> removeCustomer(String customerId) async {
    await _api.deleteCustomer(customerId);
    _customers = _customers.where((c) => c.id != customerId).toList();
    _lastSyncedAt = DateTime.now();
    _notify();
  }

  // -------------------- TRANSACTION MUTATIONS --------------------

  Future<LedgerTransaction> addTransaction({
    required Customer customer,
    required String glassModel,
    required String description,
    required int quantity,
    required EntryDirection direction,
    required EntryType type,
    DateTime? deadline,
  }) async {
    final draft = LedgerTransaction(
      id: '',
      customerId: customer.id,
      customerName: customer.displayName,
      glassModel: glassModel,
      description: description,
      quantity: quantity,
      direction: direction,
      type: type,
      givenAt: DateTime.now(),
      deadline: deadline,
      returned: false,
      createdBy: _prefs.staffName,
    );
    final created = await _api.createTransaction(draft);
    _transactions = [created, ..._transactions];
    _lastSyncedAt = DateTime.now();
    _notify();
    return created;
  }

  Future<LedgerTransaction> editTransaction(LedgerTransaction updated) async {
    final saved = await _api.updateTransaction(updated);
    _transactions =
        _transactions.map((t) => t.id == saved.id ? saved : t).toList();
    _transactions.sort((a, b) => b.givenAt.compareTo(a.givenAt));
    _lastSyncedAt = DateTime.now();
    _notify();
    return saved;
  }

  Future<LedgerTransaction> toggleReturned(LedgerTransaction tx) async {
    final nextReturned = !tx.returned;
    final updated = tx.copyWith(
      returned: nextReturned,
      returnedAt: nextReturned ? DateTime.now() : null,
      clearReturnedAt: !nextReturned,
    );
    return editTransaction(updated);
  }

  Future<LedgerTransaction> extendDeadline(
    LedgerTransaction tx,
    DateTime newDeadline,
  ) async {
    final updated = tx.copyWith(deadline: newDeadline);
    return editTransaction(updated);
  }

  Future<void> removeTransaction(String id) async {
    await _api.deleteTransaction(id);
    _transactions = _transactions.where((t) => t.id != id).toList();
    _lastSyncedAt = DateTime.now();
    _notify();
  }

  // -------------------- SETTINGS --------------------

  Future<bool> testApiUrl(String url) async {
    final probe = ApiService(baseUrl: url);
    return probe.testConnection();
  }

  Future<void> updateSettings({
    required String shopName,
    required String staffName,
    required String apiBaseUrl,
    required bool autoSync,
    required int reminderHours,
  }) async {
    final oldUrl = _prefs.apiBaseUrl;
    final normalizedUrl = ApiService.normalizeBaseUrl(apiBaseUrl);

    _prefs.shopName = shopName.trim().isEmpty ? 'Lain Dain Shop' : shopName.trim();
    _prefs.staffName = staffName.trim().isEmpty ? 'Owner' : staffName.trim();
    _prefs.apiBaseUrl = normalizedUrl;
    _prefs.autoSync = autoSync;
    _prefs.reminderHours = reminderHours;
    await _prefs.save();

    _api.updateBaseUrl(normalizedUrl);
    _configureAutoSync();
    _notify();

    if (oldUrl != normalizedUrl) {
      _hasLoadedOnce = false;
      await refreshAll(showLoader: true);
    }
  }

  static int _byDeadlineAsc(LedgerTransaction a, LedgerTransaction b) {
    final da = a.deadline;
    final db = b.deadline;
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return da.compareTo(db);
  }
}
