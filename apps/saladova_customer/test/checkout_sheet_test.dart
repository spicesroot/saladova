import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_customer/models/cart_item.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/screens/checkout_sheet.dart';
import 'package:saladova_customer/widgets/checkout_shared_widgets.dart';

class _FakeShippingApiClient extends SaladovaApiClient {
  Map<String, dynamic>? lastCreatedPayload;
  final double shippingFee;
  final bool serviceable = true;

  _FakeShippingApiClient({
    this.shippingFee = 60.0,
  });

  @override
  Future<Map<String, dynamic>> validateEligibility(
    double latitude,
    double longitude,
  ) async {
    return {
      'isEligible': serviceable,
      'message': serviceable
          ? 'Standard courier shipping available.'
          : 'Not serviceable.',
    };
  }

  @override
  Future<Map<String, dynamic>> getShippingQuote({
    String? pincode,
    String? state,
    double? subtotal,
  }) async {
    return {
      'serviceable': serviceable,
      'shippingFee': shippingFee,
      'freeShippingThreshold': 999.0,
      'estimatedDaysMin': 3,
      'estimatedDaysMax': 5,
      'zone': {'id': 'zone-1', 'name': 'Pan India Standard'},
    };
  }

  @override
  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> payload) async {
    lastCreatedPayload = payload;
    return {
      'success': true,
      'order': {
        'orderNumber': 'ORD-TEST-001',
        'paymentStatus': 'PENDING',
      },
    };
  }
}

void main() {
  final natural = CatalogData.sampleProducts.firstWhere((p) => p.isNaturalProduct);
  final cartItems = [
    CartItem(
      id: natural.id,
      name: natural.name,
      price: natural.price,
      quantity: 2,
      image: natural.imagePath,
      tag: natural.tag,
    ),
  ];

  testWidgets(
      'Checkout renders Standard Shipping quote, COD & Payment Pending options (no Razorpay copy), and submits STANDARD_SHIPPING order',
      (tester) async {
    final api = _FakeShippingApiClient(shippingFee: 60.0);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSheet(
            apiClient: api,
            items: cartItems,
            subtotal: natural.price * 2,
            deliveryFee: 60.0,
            gst: 0.0,
            discount: 0.0,
            grandTotal: natural.price * 2 + 60.0,
            savedAddresses: const [
              {
                'id': 'addr-1',
                'label': 'Home',
                'flatHouse': '12 MG Road',
                'streetLandmark': 'Indiranagar',
                'postalCode': '560038',
                'receiverName': 'Aarav',
                'contactPhone': '9876543210',
                'latitude': 12.9716,
                'longitude': 77.5946,
              }
            ],
            onOrderPlaced: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CheckoutSectionCard), findsWidgets);
    expect(find.text('Pan India Standard'), findsOneWidget);
    expect(find.text('Estimated delivery: 3-5 business days • Free above ₹999'),
        findsOneWidget);

    // No Razorpay misleading copy
    expect(find.text('Secured via Razorpay'), findsNothing);
    expect(find.text('Cash on Delivery (COD)'), findsOneWidget);
    expect(find.text('Place Order (Payment Pending)'), findsOneWidget);

    // Select Payment Pending
    await tester.scrollUntilVisible(
      find.text('Place Order (Payment Pending)'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Place Order (Payment Pending)'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Place Order •'));
    await tester.pumpAndSettle();

    expect(api.lastCreatedPayload, isNotNull);
    expect(api.lastCreatedPayload!['deliveryPreference'], 'STANDARD_SHIPPING');
    expect(api.lastCreatedPayload!['paymentMethod'], 'PAYMENT_PENDING');
  });
}
