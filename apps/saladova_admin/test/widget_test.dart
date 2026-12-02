import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saladova_admin/core/api/admin_api_client.dart';
import 'package:saladova_admin/core/api/admin_api_exception.dart';
import 'package:saladova_admin/core/auth/admin_role.dart';
import 'package:saladova_admin/core/auth/admin_session_controller.dart';
import 'package:saladova_admin/core/auth/admin_user.dart';
import 'package:saladova_admin/features/dashboard/screens/dashboard_screen.dart';
import 'package:saladova_admin/main.dart';

void main() {
  testWidgets('Unauthenticated Admin launches to Email + Password Login without Mobile OTP', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const SaladovaAdminApp(skipSessionBootstrap: true));
    await tester.pumpAndSettle();

    expect(find.text('SALADOVA'), findsOneWidget);
    expect(find.text('Admin Sign In'), findsOneWidget);
    expect(find.text('Registered Admin Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('SIGN IN'), findsOneWidget);

    // Phone / Mobile OTP UI must be hidden for now
    expect(find.text('Mobile OTP'), findsNothing);
    expect(find.text('SEND OTP'), findsNothing);
  });

  test('Role permissions strictly separate Owner/Admin and Staff', () {
    expect(AdminNavSection.access.isAllowedFor(AdminRoleType.ownerAdmin), isTrue);
    expect(AdminNavSection.reports.isAllowedFor(AdminRoleType.ownerAdmin), isTrue);
    expect(
      AdminNavSection.subscriptions.isAllowedFor(AdminRoleType.ownerAdmin),
      isTrue,
    );

    expect(AdminNavSection.dashboard.isAllowedFor(AdminRoleType.staff), isTrue);
    expect(AdminNavSection.orders.isAllowedFor(AdminRoleType.staff), isTrue);
    expect(AdminNavSection.customers.isAllowedFor(AdminRoleType.staff), isTrue);
    expect(AdminNavSection.kitchen.isAllowedFor(AdminRoleType.staff), isTrue);
    expect(AdminNavSection.inventory.isAllowedFor(AdminRoleType.staff), isTrue);
    expect(AdminNavSection.delivery.isAllowedFor(AdminRoleType.staff), isTrue);

    expect(AdminNavSection.access.isAllowedFor(AdminRoleType.staff), isFalse);
    expect(AdminNavSection.reports.isAllowedFor(AdminRoleType.staff), isFalse);
    expect(
      AdminNavSection.subscriptions.isAllowedFor(AdminRoleType.staff),
      isFalse,
    );
    expect(AdminNavSection.suppliers.isAllowedFor(AdminRoleType.staff), isFalse);
    expect(
      AdminNavSection.notifications.isAllowedFor(AdminRoleType.staff),
      isFalse,
    );
    expect(AdminNavSection.products.isAllowedFor(AdminRoleType.ownerAdmin), isTrue);
    expect(AdminNavSection.categories.isAllowedFor(AdminRoleType.ownerAdmin), isTrue);
    expect(AdminNavSection.pricing.isAllowedFor(AdminRoleType.ownerAdmin), isTrue);
    expect(AdminNavSection.byos.isAllowedFor(AdminRoleType.ownerAdmin), isTrue);
    expect(AdminNavSection.websiteMedia.isAllowedFor(AdminRoleType.ownerAdmin), isTrue);
    expect(AdminNavSection.products.isAllowedFor(AdminRoleType.staff), isFalse);
    expect(AdminNavSection.categories.isAllowedFor(AdminRoleType.staff), isFalse);
    expect(AdminNavSection.pricing.isAllowedFor(AdminRoleType.staff), isFalse);
    expect(AdminNavSection.byos.isAllowedFor(AdminRoleType.staff), isFalse);
    expect(AdminNavSection.websiteMedia.isAllowedFor(AdminRoleType.staff), isFalse);
  });

  test('AdminApiClient validates HTTP errors and refreshes once on 401', () async {
    int refreshCalls = 0;
    int metricsCalls = 0;

    final mockHttp = MockClient((req) async {
      if (req.url.path.endsWith('/auth/admin/refresh-token')) {
        refreshCalls++;
        return http.Response(
          jsonEncode({
            'success': true,
            'tokens': {
              'accessToken': 'fresh-access-token',
              'refreshToken': 'fresh-refresh-token',
            },
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/admin/dashboard/metrics')) {
        metricsCalls++;
        if (metricsCalls == 1) {
          return http.Response(
            jsonEncode({'message': 'Expired'}),
            401,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': {'totalOrdersToday': 7}}),
          200,
        );
      }
      return http.Response(jsonEncode({'message': 'Forbidden'}), 403);
    });

    final client = AdminApiClient(
      baseUrl: 'http://localhost:3000/api/v1',
      httpClient: mockHttp,
    )..setTokens(accessToken: 'stale-token', refreshToken: 'refresh-1');

    final data = await client.getAdminDashboardMetrics();
    expect(refreshCalls, 1);
    expect(metricsCalls, 2);
    expect(data['totalOrdersToday'], 7);
    expect(client.accessToken, 'fresh-access-token');

    await expectLater(
      client.getAdminUsers(),
      throwsA(
        isA<AdminApiException>().having(
          (e) => e.isForbidden,
          'isForbidden',
          isTrue,
        ),
      ),
    );
  });

  testWidgets('Staff shell hides Governance/Finance links while Dashboard renders real data', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockHttp = MockClient((req) async {
      if (req.url.path.endsWith('/admin/operations/kitchen/dashboard')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'kitchen': {
                'name': 'Real Backend Kitchen',
                'code': 'K-01',
                'serviceRadiusKm': 6.0,
                'dailyCapacityOrders': 150,
                'openingTime': '07:00',
                'closingTime': '21:00',
              },
              'metrics': {
                'totalTodayOrders': 14,
                'receivedCount': 2,
                'confirmedCount': 3,
                'preparingCount': 4,
                'readyDispatchCount': 1,
                'dispatchedCount': 2,
                'deliveredCount': 2,
                'scheduledSubsCount': 9,
                'activeBatches': 2,
                'totalMealsToPrepare': 23,
              },
            },
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/admin/dashboard/metrics')) {
        return http.Response(
          jsonEncode({'success': true, 'data': {'totalOrdersToday': 14}}),
          200,
        );
      }
      if (req.url.path.endsWith('/admin/inventory/valuation')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'totalStockValuation': 42500, 'lowStockCount': 1},
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/admin/inventory/alerts/low-stock')) {
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      }
      if (req.url.path.endsWith('/admin/operations/delivery/dashboard')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'metrics': {'readyOrders': 1, 'outForDelivery': 2}},
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final client = AdminApiClient(
      baseUrl: 'http://localhost:3000/api/v1',
      httpClient: mockHttp,
    )..setTokens(accessToken: 'staff-token');

    final session = _PreAuthSessionController(
      apiClient: client,
      user: const AdminUser(
        id: 'staff-1',
        phone: '+919876540099',
        fullName: 'Staff Operator',
        role: AdminRoleType.staff,
        rawRole: 'Staff',
        isActive: true,
      ),
    );

    await tester.pumpWidget(
      SaladovaAdminApp(sessionController: session, skipSessionBootstrap: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('Real Backend Kitchen (K-01)'), findsOneWidget);
    expect(find.text('23 / 150'), findsOneWidget);
    expect(find.text('14'), findsWidgets);
    expect(find.text('View Orders'), findsOneWidget);

    // Staff must NOT see Owner/Admin-only navigation links
    expect(find.text('Admin Users & Audit Logs'), findsNothing);
    expect(find.text('Reports & Analytics'), findsNothing);
    expect(find.text('Subscription Engine'), findsNothing);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });
}

class _PreAuthSessionController extends AdminSessionController {
  final AdminUser _fixedUser;

  _PreAuthSessionController({
    required super.apiClient,
    required AdminUser user,
  }) : _fixedUser = user;

  @override
  bool get isBootstrapping => false;

  @override
  bool get isAuthenticated => true;

  @override
  AdminUser? get currentUser => _fixedUser;

  @override
  AdminRoleType? get currentRole => _fixedUser.role;
}
