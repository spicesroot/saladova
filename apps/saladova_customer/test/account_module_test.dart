import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/screens/account/account_tab_view.dart';
import 'package:saladova_customer/screens/account/address_book_screen.dart';
import 'package:saladova_customer/screens/account/contact_us_screen.dart';
import 'package:saladova_customer/screens/account/edit_profile_screen.dart';
import 'package:saladova_customer/screens/account/legal_info_screen.dart';
import 'package:saladova_customer/screens/account/order_history_screen.dart';
import 'package:saladova_customer/screens/account/saved_products_screen.dart';
import 'package:saladova_customer/screens/entry/phone_login_screen.dart';
import 'package:saladova_customer/screens/subscription/my_subscriptions_landing_view.dart';
import 'package:saladova_customer/services/customer_session_service.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

class _FakeApiClient extends SaladovaApiClient {
  CustomerProfile fakeProfile;
  bool shouldFailOrders = false;
  bool shouldFailAddresses = false;
  bool shouldFailSaved = false;
  bool shouldFailPublicInfo = false;
  List<Map<String, dynamic>> fakeOrders = [];
  Map<String, Map<String, dynamic>> fakeOrderDetails = {};
  List<Map<String, dynamic>> fakeAddresses = [];
  List<Map<String, dynamic>> fakeSavedRows = [];
  Map<String, dynamic> fakePublicInfo = {
    'legal': {
      'termsOfUse': null,
      'privacyPolicy': null,
      'refundPolicy': 'Configured refund policy from backend.',
    },
    'contact': {
      'supportPhone': '+918049102800',
      'supportEmail': null,
      'supportWhatsapp': null,
    },
  };
  bool logoutCalled = false;

  _FakeApiClient({required this.fakeProfile}) : super(baseUrl: 'http://localhost:3000/api/v1');

  @override
  Future<CustomerProfile> getCustomerProfile() async => fakeProfile;

  @override
  Future<CustomerProfile> updateCustomerProfile({
    required String fullName,
    String? email,
    String? wellnessGoal,
  }) async {
    fakeProfile = fakeProfile.copyWith(
      fullName: fullName,
      email: (email != null && email.isNotEmpty) ? email : null,
      clearEmail: email == null || email.isEmpty,
      wellnessGoal: wellnessGoal ?? fakeProfile.wellnessGoal,
    );
    return fakeProfile;
  }

  @override
  Future<void> logoutCustomer() async {
    logoutCalled = true;
  }

  @override
  Future<List<Map<String, dynamic>>> getCustomerOrders() async {
    if (shouldFailOrders) {
      throw const SaladovaApiException('Network timeout', statusCode: 503);
    }
    return List<Map<String, dynamic>>.from(fakeOrders);
  }

  @override
  Future<Map<String, dynamic>> getCustomerOrderById(String orderId) async {
    if (shouldFailOrders) {
      throw const SaladovaApiException('Order lookup failed', statusCode: 500);
    }
    return fakeOrderDetails[orderId] ??
        fakeOrders.firstWhere((o) => o['id'] == orderId, orElse: () => {});
  }

  @override
  Future<List<Map<String, dynamic>>> getCustomerAddresses() async {
    if (shouldFailAddresses) {
      throw const SaladovaApiException('Failed to fetch addresses', statusCode: 500);
    }
    return List<Map<String, dynamic>>.from(fakeAddresses);
  }

  @override
  Future<Map<String, dynamic>> createCustomerAddress(Map<String, dynamic> payload) async {
    final created = {
      'id': 'addr-new-${fakeAddresses.length + 1}',
      ...payload,
    };
    if (payload['isDefault'] == true) {
      for (final a in fakeAddresses) {
        a['isDefault'] = false;
      }
    }
    fakeAddresses.add(created);
    return created;
  }

  @override
  Future<Map<String, dynamic>> updateCustomerAddress(String id, Map<String, dynamic> payload) async {
    final idx = fakeAddresses.indexWhere((a) => a['id'] == id);
    if (idx != -1) {
      if (payload['isDefault'] == true) {
        for (final a in fakeAddresses) {
          a['isDefault'] = false;
        }
      }
      fakeAddresses[idx] = {...fakeAddresses[idx], ...payload};
      return fakeAddresses[idx];
    }
    return {};
  }

  @override
  Future<void> deleteCustomerAddress(String id) async {
    fakeAddresses.removeWhere((a) => a['id'] == id);
  }

  @override
  Future<List<Map<String, dynamic>>> getSavedProducts() async {
    if (shouldFailSaved) {
      throw const SaladovaApiException('Saved fetch error', statusCode: 500);
    }
    return List<Map<String, dynamic>>.from(fakeSavedRows);
  }

  @override
  Future<void> removeSavedProduct(String productId) async {
    fakeSavedRows.removeWhere(
      (r) => r['productId'] == productId || r['product']?['id'] == productId,
    );
  }

  @override
  Future<Map<String, dynamic>> getPublicConfigInfo() async {
    if (shouldFailPublicInfo) {
      throw const SaladovaApiException('Config unavailable', statusCode: 500);
    }
    return fakePublicInfo;
  }
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('Account screen renders profile, 6-item menu (no Cooking Instructions), Edit Profile, and Logout', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeClient = _FakeApiClient(
      fakeProfile: const CustomerProfile(
        id: 'cust-1',
        phone: '+919876543210',
        fullName: 'Rohan Nair',
        email: 'rohan@saladova.com',
        wellnessGoal: 'PROTEIN_FOCUS',
      ),
    );
    final session = CustomerSessionManager(apiClient: fakeClient);
    await session.persistAuthResponse({
      'tokens': {'accessToken': 'test-jwt', 'refreshToken': 'test-refresh'},
      'customer': fakeClient.fakeProfile.toJson(),
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: AccountTabView(
            sessionManager: session,
            isDesktop: false,
            hasFloatingCartBar: false,
            activeSubscriptionCount: 0,
            savedCount: 1,
            selectedAddressId: null,
            deliveryConfig: const DeliveryConfig(),
            catalogProducts: CatalogData.sampleProducts,
            savedProductIds: const {'prod-001'},
            onOpenSubscriptions: () {},
            onStartShopping: () {},
            onExploreProducts: () {},
            onAddToCart: (_, __) {},
            onSavedChanged: (_, __) async {},
            onAddressesSynced: (_) {},
            onSelectActiveAddress: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rohan Nair'), findsOneWidget);
    expect(find.text('+919876543210'), findsOneWidget);
    expect(find.text('rohan@saladova.com'), findsOneWidget);

    for (final label in const [
      'Subscription',
      'Order History',
      'Address Book',
      'Saved',
      'Terms of Use',
      'Contact Us',
      'Logout',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Cooking Instructions'), findsNothing);

    // Verify Edit Profile updates and reloads profile
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expect(find.byType(EditProfileScreen), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Rohan K. Nair');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Rohan K. Nair'), findsOneWidget);

    // Verify Logout confirmation dialog clears credentials and navigates to PhoneLoginScreen
    await tester.scrollUntilVisible(find.text('Logout'), 100);
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(find.text('Log Out?'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Logout'));
    await tester.pumpAndSettle();
    expect(fakeClient.logoutCalled, isTrue);
    expect(session.hasAuthenticatedSession, isFalse);
    expect(find.byType(PhoneLoginScreen), findsOneWidget);
  });

  testWidgets('MySubscriptionsLandingView handles empty, error, active, and past subscription states distinctly', (tester) async {
    bool exploreTapped = false;
    bool retryTapped = false;

    // 1. Error state != Empty state
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MySubscriptionsLandingView(
            activeSubscriptions: const [],
            errorMessage: 'Network down',
            onRetry: () => retryTapped = true,
            onGetSubscription: () => exploreTapped = true,
            onManageSubscription: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Unable to Load Subscriptions'), findsOneWidget);
    expect(find.text('No Subscriptions Yet'), findsNothing);
    await tester.tap(find.text('Retry'));
    expect(retryTapped, isTrue);

    // 2. Empty state -> No Subscriptions Yet + Explore Subscriptions
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MySubscriptionsLandingView(
            activeSubscriptions: const [],
            onGetSubscription: () => exploreTapped = true,
            onManageSubscription: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('No Subscriptions Yet'), findsOneWidget);
    expect(
      find.text("You haven't subscribed to a meal plan yet. Explore our subscription options and enjoy fresh meals planned around your routine."),
      findsOneWidget,
    );
    await tester.tap(find.text('Explore Subscriptions'));
    expect(exploreTapped, isTrue);

    // 3. Past subscriptions without active subscription -> No Active Subscription + History
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MySubscriptionsLandingView(
            activeSubscriptions: const [
              {
                'id': 'sub-old-1',
                'subscriptionNumber': 'SLD-SUB-900',
                'status': 'EXPIRED',
                'totalEntitlement': 12,
                'expiryDate': '2026-10-01T00:00:00Z',
                'plan': {'name': '14-Day Active Protein'},
              },
            ],
            onGetSubscription: () {},
            onManageSubscription: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('NO ACTIVE SUBSCRIPTION'), findsOneWidget);
    expect(find.text('Subscription History'), findsOneWidget);
    expect(find.text('14-Day Active Protein'), findsOneWidget);
  });

  testWidgets('OrderHistoryScreen tests error vs empty vs populated + OrderDetailScreen', (tester) async {
    bool startShoppingCalled = false;
    final fakeClient = _FakeApiClient(
      fakeProfile: const CustomerProfile(
        id: 'cust-1',
        phone: '+919876543210',
        wellnessGoal: 'EVERYDAY_WELLNESS',
      ),
    )..shouldFailOrders = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: OrderHistoryScreen(
          apiClient: fakeClient,
          onStartShopping: () => startShoppingCalled = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could Not Load Order History'), findsOneWidget);
    expect(find.text('No Orders Yet'), findsNothing);

    // Retry when API succeeds with empty list -> shows No Orders Yet + Start Shopping
    fakeClient.shouldFailOrders = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No Orders Yet'), findsOneWidget);
    expect(
      find.text("You haven't placed any orders yet. Discover fresh salads, delicious wraps, refreshing smoothies, and natural products."),
      findsOneWidget,
    );
    await tester.tap(find.text('Start Shopping'));
    await tester.pumpAndSettle();
    expect(startShoppingCalled, isTrue);

    // Populated Order list -> opens OrderDetailScreen
    fakeClient.fakeOrders = [
      {
        'id': 'ord-1',
        'orderNumber': 'SLD-ORD-101',
        'status': 'CONFIRMED',
        'createdAt': '2026-11-26T10:00:00Z',
        'deliveryDate': '2026-11-26T00:00:00Z',
        'subtotalAmount': '349.00',
        'deliveryFee': '0.00',
        'discountAmount': '0.00',
        'totalAmount': '349.00',
        'paymentStatus': 'PENDING',
        'paymentMethod': 'UPI',
        'items': [
          {
            'itemNameSnapshot': 'Avocado Zest & Quinoa Crunch',
            'quantity': '1',
            'totalPriceSnapshot': '349.00',
          },
        ],
        'deliveryAddress': {
          'label': 'Home',
          'flatHouse': 'Flat 204',
          'streetLandmark': 'Horamavu Main Road',
          'postalCode': '560043',
          'contactPhone': '+919876543210',
        },
        'deliverySlot': {
          'name': 'Power Lunch',
          'startTime': '12:00',
          'endTime': '14:00',
        },
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: OrderHistoryScreen(
          key: const ValueKey('populated_orders'),
          apiClient: fakeClient,
          onStartShopping: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('#SLD-ORD-101'), findsOneWidget);
    expect(find.text('1× Avocado Zest & Quinoa Crunch'), findsOneWidget);

    await tester.tap(find.text('#SLD-ORD-101'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.text('Order #SLD-ORD-101'), findsOneWidget);
    expect(find.text('₹349.00'), findsWidgets);
  });

  testWidgets('AddressBook, SavedProducts, LegalInfo & ContactUs handle real configured vs empty states', (tester) async {
    final fakeClient = _FakeApiClient(
      fakeProfile: const CustomerProfile(
        id: 'cust-1',
        phone: '+919876543210',
        wellnessGoal: 'EVERYDAY_WELLNESS',
      ),
    );
    final session = CustomerSessionManager(apiClient: fakeClient);
    await session.persistAuthResponse({
      'tokens': {'accessToken': 'test-jwt'},
      'customer': fakeClient.fakeProfile.toJson(),
    });

    // LegalInfo: shows published Refund Policy + pending CMS for Terms/Privacy
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: LegalInfoScreen(apiClient: fakeClient),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Configured refund policy from backend.'), findsOneWidget);
    expect(find.text('PENDING CMS'), findsNWidgets(2));

    // ContactUs: shows only configured supportPhone, no fake email/whatsapp
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ContactUsScreen(apiClient: fakeClient),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('+918049102800'), findsOneWidget);
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('Email'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);

    // AddressBook: empty -> add manually -> displays saved address -> delete
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AddressBookScreen(
          sessionManager: session,
          deliveryConfig: const DeliveryConfig(),
          onAddressesSynced: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No Saved Addresses Yet'), findsOneWidget);

    await tester.tap(find.text('Add New Address'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter Address Manually'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Flat 101');
    await tester.enterText(fields.at(1), 'Horamavu Lake Road');
    await tester.ensureVisible(find.text('Save Address'));
    await tester.tap(find.text('Save Address'));
    await tester.pumpAndSettle();

    expect(find.text('Flat 101, Horamavu Lake Road'), findsOneWidget);
    expect(find.text('DEFAULT'), findsOneWidget);

    // SavedProducts: empty state w/ Explore Products
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SavedProductsScreen(
          sessionManager: session,
          catalogProducts: CatalogData.sampleProducts,
          initialSavedIds: const {},
          onAddToCart: (_, __) {},
          onExploreProducts: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No Saved Products Yet'), findsOneWidget);
    expect(find.text('Explore Products'), findsOneWidget);
  });
}
