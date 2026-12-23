import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/customer.dart';
import '../models/ledger_transaction.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiService {
  ApiService({
    required String baseUrl,
    http.Client? client,
  })  : _baseUrl = normalizeBaseUrl(baseUrl),
        _client = client ?? http.Client();

  static const String defaultBaseUrl =
      'https://6b2a88ed9778255df634baa7.mockapi.io/api/v1';

  static const Duration _timeout = Duration(seconds: 15);

  String _baseUrl;
  final http.Client _client;

  String get baseUrl => _baseUrl;

  void updateBaseUrl(String value) {
    _baseUrl = normalizeBaseUrl(value);
  }

  static String normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    // Strip accidental :endpoint suffix and any trailing slashes left behind.
    if (trimmed.endsWith('/:endpoint')) {
      trimmed = trimmed.substring(0, trimmed.length - '/:endpoint'.length);
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl/$path');

  Map<String, String> get _headers => const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Server took too long. Check internet and retry.');
    } on SocketException {
      throw const ApiException('No internet connection. Cannot reach shop API.');
    } on http.ClientException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } on FormatException {
      throw const ApiException('Invalid response format received from API.');
    }
  }

  void _ensureOk(http.Response response, String action) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw ApiException(
      '$action failed (HTTP ${response.statusCode}).',
      statusCode: response.statusCode,
    );
  }

  Future<bool> testConnection() async {
    return _run(() async {
      final response =
          await _client.get(_uri('customers'), headers: _headers).timeout(_timeout);
      _ensureOk(response, 'Connection check');
      return true;
    });
  }

  // -------------------- CUSTOMERS --------------------

  Future<List<Customer>> fetchCustomers() async {
    return _run(() async {
      final response =
          await _client.get(_uri('customers'), headers: _headers).timeout(_timeout);
      _ensureOk(response, 'Loading customers');
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Customer.fromJson)
          .toList();
    });
  }

  Future<Customer> createCustomer(Customer customer) async {
    return _run(() async {
      final response = await _client
          .post(
            _uri('customers'),
            headers: _headers,
            body: jsonEncode(customer.toJson()),
          )
          .timeout(_timeout);
      _ensureOk(response, 'Creating customer');
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      return Customer.fromJson(decoded);
    });
  }

  Future<Customer> updateCustomer(Customer customer) async {
    return _run(() async {
      final response = await _client
          .put(
            _uri('customers/${customer.id}'),
            headers: _headers,
            body: jsonEncode(customer.toJson()),
          )
          .timeout(_timeout);
      _ensureOk(response, 'Updating customer');
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      return Customer.fromJson(decoded);
    });
  }

  Future<void> deleteCustomer(String id) async {
    return _run(() async {
      final response = await _client
          .delete(_uri('customers/$id'), headers: _headers)
          .timeout(_timeout);
      _ensureOk(response, 'Deleting customer');
    });
  }

  // -------------------- TRANSACTIONS --------------------

  Future<List<LedgerTransaction>> fetchTransactions() async {
    return _run(() async {
      final response = await _client
          .get(_uri('transactions'), headers: _headers)
          .timeout(_timeout);
      _ensureOk(response, 'Loading entries');
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(LedgerTransaction.fromJson)
          .toList();
    });
  }

  Future<LedgerTransaction> createTransaction(LedgerTransaction tx) async {
    return _run(() async {
      final response = await _client
          .post(
            _uri('transactions'),
            headers: _headers,
            body: jsonEncode(tx.toJson()),
          )
          .timeout(_timeout);
      _ensureOk(response, 'Saving entry');
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      return LedgerTransaction.fromJson(decoded);
    });
  }

  Future<LedgerTransaction> updateTransaction(LedgerTransaction tx) async {
    return _run(() async {
      final response = await _client
          .put(
            _uri('transactions/${tx.id}'),
            headers: _headers,
            body: jsonEncode(tx.toJson()),
          )
          .timeout(_timeout);
      _ensureOk(response, 'Updating entry');
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      return LedgerTransaction.fromJson(decoded);
    });
  }

  Future<void> deleteTransaction(String id) async {
    return _run(() async {
      final response = await _client
          .delete(_uri('transactions/$id'), headers: _headers)
          .timeout(_timeout);
      _ensureOk(response, 'Deleting entry');
    });
  }
}
