import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_customer/models/cart_item.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/screens/checkout_sheet.dart';
import 'package:saladova_customer/widgets/checkout_shared_widgets.dart';

class _FakeDeliveryOptionsApiClient extends SaladovaApiClient {
  final bool deliverNowAvailable;
  final String? deliverNowReason;
  final List<Map<String, dynamic>> slots;
  Map<String, dynamic>? lastCreatedPayload;

  _FakeDeliveryOptionsApiClient({
    required this.deliverNowAvailable,
    this.deliverNowReason,
    required this.slots,
  });

  @override
  Future<Map<String, dynamic>> validateEligibility(
    double latitude,
    double longitude,
  ) async {
    return {
      'isEligible': true,
      'kitchen': {'name': 'SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)'},
      'message': 'Delivery available.',
    };
  }

  @override
  Future<Map<String, dynamic>> getOrderDeliveryOptions({String? date}) async {
    final chosenDate = date ?? '2026-11-26';
    return {
      'kitchenId': 'kitchen-1',
      'kitchenName': 'SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)',
      'deliverNow': {
        'isAvailable': deliverNowAvailable,
        'deliveryDate': '2026-11-26',
        'earliestSlot': deliverNowAvailable ? slots.first : null,
        'reason': deliverNowReason,
      },
      'scheduledDelivery': {
        'selectedDate': chosenDate,
        'availableDates': [
          {'date': '2026-11-26', 'isToday': true},
          {'date': '2026-11-27', 'isToday': false},
        ],
        'slots': slots,
      },
    };
  }

  @override
  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> payload) async {
    lastCreatedPayload = payload;
    return {
      'success': true,
      'order': {
        'orderNumber': 'SLD-TEST-001',
        'paymentStatus': 'PENDING',
      },
    };
  }
}

void main() {
  final salad = CatalogData.sampleProducts.firstWhere((p) => !p.isNaturalProduct);
  final natural = CatalogData.sampleProducts.firstWhere((p) => p.isNaturalProduct);
  final mixedItems = [
    CartItem(
      id: salad.id,
      name: salad.name,
      price: salad.price,
      quantity: 1,
      image: salad.imagePath,
      tag: salad.tag,
    ),
    CartItem(
      id: natural.id,
      name: natural.name,
      price: natural.price,
      quantity: 1,
      image: natural.imagePath,
      tag: natural.tag,
    ),
  ];

  testWidgets(
      'Regular Checkout uses shared components, supports mixed Fresh+Natural under Deliver Now and Schedule Delivery, preserves inputs across switches, and blocks closed slots/unavailable modes',
      (tester) async {
    final api = _FakeDeliveryOptionsApiClient(
      deliverNowAvailable: true,
      slots: [
        {
          'id': 'slot-lunch',
          'name': 'Power Lunch',
          'startTime': '12:00',
          'endTime': '14:00',
          'cutoffDescription': '09:30 IST same day',
          'remainingCapacity': 20,
          'isSelectable': true,
        },
        {
          'id': 'slot-morning',
          'name': 'Morning Refresh',
          'startTime': '07:30',
          'endTime': '09:30',
          'cutoffDescription': '20:00 IST previous day',
          'remainingCapacity': 0,
          'isSelectable': false,
          'unavailableReason': 'Cutoff closed (20:00 IST previous day)',
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSheet(
            items: mixedItems,
            subtotal: salad.price + natural.price,
            deliveryFee: 0,
            discount: 0,
            gst: (salad.price + natural.price) * 0.05,
            grandTotal: (salad.price + natural.price) * 1.05,
            apiClient: api,
            onOrderPlaced: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Shared Checkout components used
    expect(find.byType(CheckoutFormField), findsNWidgets(5));
    expect(find.byType(CheckoutSectionCard), findsWidgets);
    expect(find.byType(CheckoutSelectionCard), findsWidgets);
    expect(find.byType(CheckoutBottomActionBar), findsOneWidget);

    // Mixed cart items present in combined Order Summary
    expect(find.text('${salad.name} ×1'), findsOneWidget);
    expect(find.text('${natural.name} ×1'), findsOneWidget);

    // Edit receiver & instructions before switching delivery modes
    await tester.enterText(find.byType(TextFormField).first, 'Rohan Verma');
    await tester.enterText(find.byType(TextFormField).last, 'Call on arrival');

    // Switch to Schedule Delivery -> verify date & slot selector appears and expired slot cannot be chosen
    await tester.scrollUntilVisible(
      find.text('Schedule Delivery'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Schedule Delivery'));
    await tester.pumpAndSettle();

    expect(find.text('SELECT DELIVERY DATE'), findsOneWidget);
    expect(find.text('SELECT TIME SLOT'), findsOneWidget);
    expect(find.text('Cutoff closed (20:00 IST previous day)'), findsOneWidget);

    // Scroll Morning Refresh into view and confirm tapping closed slot does NOT select it
    await tester.scrollUntilVisible(
      find.text('Morning Refresh'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Morning Refresh'));
    await tester.pumpAndSettle();

    // Receiver details preserved across mode switch
    expect(find.text('Rohan Verma'), findsOneWidget);
    expect(find.text('Call on arrival'), findsOneWidget);

    // Submit under Schedule Delivery with combined Fresh + Natural cart
    await tester.tap(find.textContaining('Pay & Place Order'));
    await tester.pumpAndSettle();
    expect(api.lastCreatedPayload?['deliveryPreference'], 'SCHEDULED');
    expect(api.lastCreatedPayload?['deliverySlotId'], 'slot-lunch');
    expect((api.lastCreatedPayload?['items'] as List).length, 2);
  });

  testWidgets(
      'Regular Checkout disables Deliver Now when backend reports unavailable and submits via Deliver Now when available',
      (tester) async {
    final unavailableApi = _FakeDeliveryOptionsApiClient(
      deliverNowAvailable: false,
      deliverNowReason: 'Kitchen closed for today. Please choose Schedule Delivery.',
      slots: [
        {
          'id': 'slot-lunch',
          'name': 'Power Lunch',
          'startTime': '12:00',
          'endTime': '14:00',
          'cutoffDescription': '09:30 IST same day',
          'remainingCapacity': 15,
          'isSelectable': true,
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSheet(
            items: mixedItems,
            subtotal: salad.price + natural.price,
            deliveryFee: 0,
            discount: 0,
            gst: 30,
            grandTotal: salad.price + natural.price + 30,
            apiClient: unavailableApi,
            onOrderPlaced: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('UNAVAILABLE'), findsOneWidget);
    expect(
      find.text('Kitchen closed for today. Please choose Schedule Delivery.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Regular Checkout submits combined Fresh+Natural order via Deliver Now when available',
      (tester) async {
    final availableApi = _FakeDeliveryOptionsApiClient(
      deliverNowAvailable: true,
      slots: [
        {
          'id': 'slot-lunch',
          'name': 'Power Lunch',
          'startTime': '12:00',
          'endTime': '14:00',
          'cutoffDescription': '09:30 IST same day',
          'remainingCapacity': 12,
          'isSelectable': true,
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSheet(
            items: mixedItems,
            subtotal: salad.price + natural.price,
            deliveryFee: 0,
            discount: 0,
            gst: 30,
            grandTotal: salad.price + natural.price + 30,
            apiClient: availableApi,
            onOrderPlaced: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AVAILABLE'), findsOneWidget);
    await tester.tap(find.textContaining('Pay & Place Order'));
    await tester.pumpAndSettle();

    expect(availableApi.lastCreatedPayload?['deliveryPreference'], 'DELIVER_NOW');
    expect(availableApi.lastCreatedPayload?['deliverySlotId'], 'slot-lunch');
    expect((availableApi.lastCreatedPayload?['items'] as List).length, 2);
    expect(find.text('Order Placed Successfully!'), findsOneWidget);
  });
}
