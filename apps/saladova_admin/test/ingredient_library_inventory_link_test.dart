import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_admin/core/api/admin_api_client.dart';
import 'package:saladova_admin/core/auth/admin_session_controller.dart';
import 'package:saladova_admin/features/catalog/screens/ingredient_library_screen.dart';

class _FakeIngredientLibraryApiClient extends AdminApiClient {
  int addCalls = 0;
  int updateCalls = 0;
  Map<String, dynamic>? lastAddArgs;
  Map<String, dynamic>? lastUpdateArgs;

  final List<Map<String, dynamic>> inventoryItems = [
    {
      'id': 'inv-romaine',
      'sku': 'INV-ROMAINE-01',
      'name': 'Romaine Lettuce',
      'division': 'SALADOVA_FRESH',
      'category': 'PRODUCE',
      'unitOfMeasure': 'g',
      'availableStock': 850,
    },
    {
      'id': 'inv-almonds',
      'sku': 'INV-ALMONDS-01',
      'name': 'Roasted Almonds',
      'division': 'SALADOVA_FRESH',
      'category': 'DRY_GOODS',
      'unitOfMeasure': 'kg',
      'availableStock': 4.5,
    },
    {
      'id': 'inv-vinegar',
      'sku': 'INV-SPICES-VINEGAR',
      'name': 'Coconut Vinegar 500ml',
      'division': 'SPICES_ROOTS_PANTRY',
      'category': 'FINISHED_GOODS',
      'unitOfMeasure': 'pcs',
      'availableStock': 25,
    },
  ];

  final List<Map<String, dynamic>> groups = [
    {'key': 'VEGGIES', 'label': 'Veggies & Greens', 'displayOrder': 1},
  ];

  final List<Map<String, dynamic>> items = [
    {
      'id': 'ing-unlinked',
      'name': 'Cherry Tomatoes',
      'groupKey': 'VEGGIES',
      'imagePath': '',
      'displayOrder': 1,
      'isVisible': true,
      'price': 20.0,
      'grams': 40,
    },
  ];

  Map<String, dynamic> _libraryPayload() {
    final enriched = items.map((item) {
      final invId = item['inventoryItemId']?.toString();
      final inv = invId == null
          ? null
          : inventoryItems.where((i) => i['id'] == invId).firstOrNull;
      return {
        ...item,
        if (inv != null) 'inventoryItem': inv,
      };
    }).toList();
    return {
      'categoryId': 'cat-salads',
      'isSaladBaseline': true,
      'hasLibrary': true,
      'groups': groups,
      'items': enriched,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getIngredientLibraryCategories() async {
    return [
      {
        'id': 'cat-salads',
        'code': 'READY_SALADS',
        'name': 'Ready Salads',
        'isSaladBaseline': true,
        'hasLibrary': true,
      },
    ];
  }

  @override
  Future<Map<String, dynamic>> getIngredientLibrary({
    String? categoryId,
    bool includeHidden = true,
  }) async {
    return _libraryPayload();
  }

  @override
  Future<List<dynamic>> getInventoryItems({
    String? division,
    String? category,
    String? search,
    bool? lowStockOnly,
  }) async {
    return inventoryItems;
  }

  @override
  Future<Map<String, dynamic>> addIngredientLibraryItem({
    required String name,
    required String groupKey,
    required String imagePath,
    double? price,
    int? grams,
    String? categoryId,
    String? inventoryItemId,
    String? unitOfMeasure,
  }) async {
    addCalls++;
    lastAddArgs = {
      'name': name,
      'groupKey': groupKey,
      'inventoryItemId': inventoryItemId,
      'unitOfMeasure': unitOfMeasure,
    };
    items.add({
      'id': 'ing-${items.length + 1}',
      'name': name,
      'groupKey': groupKey,
      'imagePath': imagePath,
      'displayOrder': items.length + 1,
      'isVisible': true,
      if (price != null) 'price': price,
      if (grams != null) 'grams': grams,
      if (inventoryItemId != null) 'inventoryItemId': inventoryItemId,
      if (unitOfMeasure != null) 'unitOfMeasure': unitOfMeasure,
    });
    return _libraryPayload();
  }

  @override
  Future<Map<String, dynamic>> updateIngredientLibraryItem(
    String itemId, {
    required String name,
    required String imagePath,
    bool? isVisible,
    double? price,
    int? grams,
    String? categoryId,
    String? inventoryItemId,
    bool clearInventoryLink = false,
    String? unitOfMeasure,
  }) async {
    updateCalls++;
    lastUpdateArgs = {
      'itemId': itemId,
      'name': name,
      'inventoryItemId': inventoryItemId,
      'clearInventoryLink': clearInventoryLink,
      'unitOfMeasure': unitOfMeasure,
    };
    final idx = items.indexWhere((i) => i['id'] == itemId);
    if (idx != -1) {
      final updated = Map<String, dynamic>.from(items[idx]);
      updated['name'] = name;
      updated['imagePath'] = imagePath;
      if (isVisible != null) updated['isVisible'] = isVisible;
      if (price != null) updated['price'] = price;
      if (grams != null) updated['grams'] = grams;
      if (clearInventoryLink) {
        updated.remove('inventoryItemId');
      } else if (inventoryItemId != null) {
        updated['inventoryItemId'] = inventoryItemId;
      }
      if (unitOfMeasure != null) {
        updated['unitOfMeasure'] = unitOfMeasure;
      }
      items[idx] = updated;
    }
    return _libraryPayload();
  }
}

void main() {
  testWidgets(
    'Ingredient Library supports linking, searching, changing, removing, persisting, and rejecting incompatible units',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeApi = _FakeIngredientLibraryApiClient();
      final session = AdminSessionController(apiClient: fakeApi);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: IngredientLibraryScreen(session: session),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Existing unlinked ingredient and group render properly
      expect(find.text('Veggies & Greens (1)'), findsOneWidget);
      expect(find.text('Cherry Tomatoes'), findsOneWidget);

      // 1. Create an ingredient and link an Inventory Item (Romaine Lettuce)
      await tester.tap(find.text('Add Ingredient'));
      await tester.pumpAndSettle();

      // Inventory items display name, SKU, division, unit, and available stock
      expect(find.text('Romaine Lettuce (INV-ROMAINE-01)'), findsOneWidget);
      expect(
        find.text('SALADOVA_FRESH · Unit: g · Avail: 850 g'),
        findsOneWidget,
      );
      expect(
        find.text('SPICES_ROOTS_PANTRY · Unit: pcs · Avail: 25 pcs'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ingredient Name *'),
        'Crisp Romaine',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Search inventory by name or SKU...'),
        'INV-ROMAINE',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Romaine Lettuce (INV-ROMAINE-01)'));
      await tester.pumpAndSettle();

      // Test incompatible unit rejection (ml on a g inventory item)
      await tester.tap(find.text('g').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('ml').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Incompatible units: ingredient uses "ml" (VOLUME)'),
        findsOneWidget,
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(fakeApi.addCalls, 0);

      // Switch back to compatible unit (g) and save
      await tester.tap(find.text('ml').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('g').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(fakeApi.addCalls, 1);
      expect(fakeApi.lastAddArgs?['inventoryItemId'], 'inv-romaine');
      expect(fakeApi.lastAddArgs?['unitOfMeasure'], 'g');
      expect(find.text('Crisp Romaine'), findsOneWidget);
      expect(
        find.text('Inv: INV-ROMAINE-01 · SALADOVA_FRESH · 850 g'),
        findsOneWidget,
      );

      // 2. Reopen editor for Crisp Romaine -> verify link persists -> change link to Roasted Almonds
      final editButtons = find.byTooltip('Edit Ingredient');
      await tester.tap(editButtons.last);
      await tester.pumpAndSettle();

      expect(
        find.text('Unit: g · Available: 850 g'),
        findsOneWidget,
      );

      await tester.tap(find.text('Roasted Almonds (INV-ALMONDS-01)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(fakeApi.updateCalls, 1);
      expect(fakeApi.lastUpdateArgs?['inventoryItemId'], 'inv-almonds');
      expect(fakeApi.lastUpdateArgs?['clearInventoryLink'], false);
      expect(
        find.text('Inv: INV-ALMONDS-01 · SALADOVA_FRESH · 4.5 kg'),
        findsOneWidget,
      );

      // 3. Reopen editor -> Remove link -> verify clearInventoryLink is sent
      await tester.tap(find.byTooltip('Edit Ingredient').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(fakeApi.updateCalls, 2);
      expect(fakeApi.lastUpdateArgs?['clearInventoryLink'], true);
      expect(
        find.text('Inv: INV-ALMONDS-01 · SALADOVA_FRESH · 4.5 kg'),
        findsNothing,
      );

      // 4. Edit existing unlinked ingredient (Cherry Tomatoes) and add a link
      await tester.tap(find.byTooltip('Edit Ingredient').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Romaine Lettuce (INV-ROMAINE-01)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(fakeApi.updateCalls, 3);
      expect(fakeApi.lastUpdateArgs?['itemId'], 'ing-unlinked');
      expect(fakeApi.lastUpdateArgs?['inventoryItemId'], 'inv-romaine');
    },
  );
}
