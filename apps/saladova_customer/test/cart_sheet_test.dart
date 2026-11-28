import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_customer/models/cart_item.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/screens/cart_sheet.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  List<CartItem> buildCartWithCatalogProducts(List<CatalogProduct> products) {
    final list = <CartItem>[];
    for (final product in products) {
      final resolvedSubtitle = product.isNaturalProduct
          ? (product.portion.trim().isNotEmpty
              ? product.portion.trim()
              : product.defaultPackSizeLabel)
          : '${product.calories} kcal • ${product.portion}';

      final existingIndex = list.indexWhere(
        (it) =>
            (product.id.isNotEmpty
                ? it.id == product.id
                : it.name == product.name) &&
            it.price == product.price &&
            (it.subtitle ?? '') == resolvedSubtitle,
      );
      if (existingIndex >= 0) {
        list[existingIndex].quantity += 1;
      } else {
        list.add(CartItem(
          id: product.id,
          name: product.name,
          price: product.price,
          quantity: 1,
          image: product.imagePath,
          tag: product.tag,
          subtitle: resolvedSubtitle,
        ));
      }
    }
    return list;
  }

  Widget wrapSheet({
    required List<CartItem> items,
    required ValueNotifier<int> revision,
    VoidCallback? onCheckout,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: Size(390, 760)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: StatefulBuilder(
              builder: (ctx, setState) {
                return CartSheet(
                  cartItems: items,
                  cartRevision: revision,
                  deliveryConfig: const DeliveryConfig(),
                  activeKitchen: const {'freeDeliveryThreshold': 499.0},
                  promoController: TextEditingController(),
                  isPromoApplied: false,
                  appliedDiscount: 0.0,
                  apiClient: SaladovaApiClient(),
                  onCartMutated: () {
                    setState(() {});
                    revision.value++;
                  },
                  onPromoUpdated: ({
                    required bool applied,
                    String? code,
                    required double discount,
                  }) {},
                  onExploreMenu: () {},
                  onProceedToCheckout: onCheckout ?? () {},
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
      'CartSheet displays multiple Natural, Fresh Food, and mixed items, handles qty/remove, hides banner, and uses full-width Checkout CTA',
      (tester) async {
    final fresh1 = CatalogData.sampleProducts
        .firstWhere((p) => !p.isNaturalProduct && p.category == 'SALADS');
    final fresh2 = CatalogData.sampleProducts
        .where((p) => !p.isNaturalProduct)
        .elementAt(1);
    final naturalProducts =
        CatalogData.sampleProducts.where((p) => p.isNaturalProduct).toList();
    final nat1 = naturalProducts[0];
    final nat2 = naturalProducts[1];

    // Scenarios 1-4: mixed Fresh Food + Natural Products (and 2 Natural + 2 Fresh)
    final items = buildCartWithCatalogProducts([nat1, nat2, fresh1, fresh2]);
    expect(items.length, 4);

    final revision = ValueNotifier<int>(0);
    bool checkoutPressed = false;

    await tester.pumpWidget(
      wrapSheet(
        items: items,
        revision: revision,
        onCheckout: () => checkoutPressed = true,
      ),
    );
    await tester.pumpAndSettle();

    // No delivery availability banner
    expect(find.textContaining('All Areas Deliverable'), findsNothing);
    expect(find.textContaining('Cloud Kitchen Radius'), findsNothing);

    // Every item in cart appears cleanly in the sheet (scroll if needed)
    expect(find.text(nat1.name), findsOneWidget);
    expect(find.text(nat2.name), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text(fresh2.name),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(fresh1.name), findsOneWidget);
    expect(find.text(fresh2.name), findsOneWidget);

    // Scroll back up to test quantity increment/decrement and item removal
    await tester.scrollUntilVisible(
      find.text(nat1.name),
      -150,
      scrollable: find.byType(Scrollable).first,
    );

    final initialSubtotal =
        items.fold<double>(0.0, (sum, it) => sum + it.total);
    expect(
      find.text('₹${initialSubtotal.toStringAsFixed(2)}'),
      findsOneWidget,
    );

    // Increment first item quantity independently
    final addIcons = find.byIcon(Icons.add_rounded);
    await tester.tap(addIcons.first);
    await tester.pumpAndSettle();
    expect(items.first.quantity, 2);
    expect(items[1].quantity, 1);

    final updatedSubtotal =
        items.fold<double>(0.0, (sum, it) => sum + it.total);
    expect(
      find.text('₹${updatedSubtotal.toStringAsFixed(2)}'),
      findsOneWidget,
    );

    // Decrement first item back to 1 then delete only first item
    await tester.tap(find.byIcon(Icons.remove_rounded).first);
    await tester.pumpAndSettle();
    expect(items.first.quantity, 1);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(items.length, 3);
    expect(find.text(nat1.name), findsNothing);
    expect(find.text(nat2.name), findsOneWidget);

    // Pricing rows present: Subtotal, Delivery Charges, GST (5%), Total Payable
    expect(find.text('Subtotal'), findsOneWidget);
    expect(find.text('Delivery Charges'), findsOneWidget);
    expect(find.text('GST (5%)'), findsOneWidget);
    expect(find.text('Total Payable'), findsOneWidget);

    // Full-width Proceed to Checkout button (matches sheet width minus 40px horizontal padding)
    final scaffoldWidth = tester.getSize(find.byType(Scaffold)).width;
    final buttonFinder = find.byType(SaladovaPrimaryButton);
    expect(buttonFinder, findsOneWidget);
    final buttonSize = tester.getSize(buttonFinder);
    expect(buttonSize.width, closeTo(scaffoldWidth - 40.0, 2.0));

    await tester.tap(buttonFinder);
    await tester.pump();
    expect(checkoutPressed, isTrue);
  });
}
