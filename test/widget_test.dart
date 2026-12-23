import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lain_dain_v2/main.dart';
import 'package:lain_dain_v2/models/customer.dart';
import 'package:lain_dain_v2/models/ledger_transaction.dart';
import 'package:lain_dain_v2/services/api_service.dart';
import 'package:lain_dain_v2/services/shop_prefs.dart';
import 'package:lain_dain_v2/state/ledger_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Model & API parsing', () {
    test('normalizeBaseUrl strips :endpoint and trailing slashes', () {
      expect(
        ApiService.normalizeBaseUrl(
          'https://example.mockapi.io/api/v1/:endpoint/',
        ),
        'https://example.mockapi.io/api/v1',
      );
      expect(
        ApiService.normalizeBaseUrl('https://example.mockapi.io/api/v1///'),
        'https://example.mockapi.io/api/v1',
      );
    });

    test('Customer.fromJson parses MockAPI customer payload', () {
      final customer = Customer.fromJson({
        'id': '1',
        'name': 'Bilal Ahmed',
        'phone': '0300-1234567',
        'shopName': 'Al-Madina Mobile',
        'notes': 'Regular buyer',
        'createdAt': 1797950916,
      });

      expect(customer.id, '1');
      expect(customer.name, 'Bilal Ahmed');
      expect(customer.initials, 'BA');
      expect(customer.toJson()['createdAt'], 1797950916);
    });

    test('LedgerTransaction.fromJson handles MockAPI seed values safely', () {
      final tx = LedgerTransaction.fromJson({
        'id': '1',
        'customerId': 'customerId 1',
        'customerName': 'customerName 1',
        'glassModel': 'iPhone 15 Pro Glass',
        'description': 'Checking fitting',
        'quantity': 8,
        'direction': 'direction 1',
        'type': 'type 1',
        'givenAt': 1797950920,
        'deadline': 1797950920,
        'returned': false,
        'returnedAt': 1797950920,
        'createdBy': 'Usman',
      });

      expect(tx.quantity, 8);
      expect(tx.direction, EntryDirection.given);
      expect(tx.hasSeedDirection, isTrue);
      expect(tx.hasSeedType, isTrue);
      expect(tx.returned, isFalse);
      expect(tx.returnedAt, isNull);
    });
  });

  group('LedgerController & UI smoke test', () {
    testWidgets('renders dashboard, computes balances, and switches tabs', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await ShopPrefs.load();

      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final mockClient = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/customers')) {
          return http.Response(
            jsonEncode([
              {
                'id': '1',
                'name': 'Bilal Ahmed',
                'phone': '0300-1112233',
                'shopName': 'Al-Madina Mobile',
                'notes': 'Hall Road',
                'createdAt': nowSec,
              },
            ]),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/transactions')) {
          return http.Response(
            jsonEncode([
              {
                'id': '10',
                'customerId': '1',
                'customerName': 'Bilal Ahmed',
                'glassModel': 'iPhone 15 Pro',
                'description': 'Will return after evening',
                'quantity': 5,
                'direction': 'given',
                'type': 'return',
                'givenAt': nowSec - 3600,
                'deadline': nowSec - 600, // overdue
                'returned': false,
                'returnedAt': 0,
                'createdBy': 'Owner',
              },
              {
                'id': '11',
                'customerId': '1',
                'customerName': 'Bilal Ahmed',
                'glassModel': 'Samsung S24 Ultra',
                'description': 'Exchange pending',
                'quantity': 2,
                'direction': 'taken',
                'type': 'exchange',
                'givenAt': nowSec - 1800,
                'deadline': nowSec + 7200,
                'returned': false,
                'returnedAt': 0,
                'createdBy': 'Ali',
              },
            ]),
            200,
          );
        }
        return http.Response('[]', 200);
      });

      final api = ApiService(
        baseUrl: ApiService.defaultBaseUrl,
        client: mockClient,
      );
      final controller = LedgerController(api: api, prefs: prefs);
      await controller.initialize();

      expect(controller.totalGivenPendingQty, 5);
      expect(controller.totalTakenPendingQty, 2);
      expect(controller.overdueTransactions.length, 1);

      final bal = controller.balanceForCustomer('1');
      expect(bal.givenPendingQty, 5);
      expect(bal.takenPendingQty, 2);
      expect(bal.netQty, 3);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(LainDainApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('Shop Pending Ledger'), findsOneWidget);
      expect(find.text('5 pcs'), findsWidgets);
      expect(find.text('2 pcs'), findsWidgets);
      expect(find.text('Samsung S24 Ultra'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('iPhone 15 Pro'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('iPhone 15 Pro'), findsOneWidget);

      // Navigate to Customers tab and open Bilal's profile.
      await tester.tap(find.text('Customers'));
      await tester.pumpAndSettle();
      expect(find.text('Bilal Ahmed'), findsOneWidget);

      await tester.tap(find.text('Bilal Ahmed'));
      await tester.pumpAndSettle();
      expect(find.text('Hum Mangty Hain'), findsOneWidget);
      expect(find.text('Wo Mangta Hai'), findsOneWidget);
      expect(find.text('Net: Hum 3 pcs zyada mangty hain'), findsOneWidget);

      controller.dispose();
    });
  });
}
