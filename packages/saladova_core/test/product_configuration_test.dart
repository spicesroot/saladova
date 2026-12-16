import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_core/saladova_core.dart';

void main() {
  group('Global Product Configuration & Selection Engine (16 Scenarios)', () {
    test('1. One mandatory option (SINGLE_OPTION) auto-selects it', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'size',
          name: 'Size',
          selectionType: ProductSelectionType.singleOption,
          pricingMode: ProductPricingMode.replaceBase,
          isRequired: true,
          minSelections: 1,
          maxSelections: 1,
          options: [
            ProductConfigOption(id: '500ml', name: '500 ml', price: 280),
          ],
        ),
      ]);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['size'], ['500ml']);
      expect(ProductConfigurationEngine.validateSelections(config, sel), isEmpty);
    });

    test('2. Multiple options with one explicit default selects only that default', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'size',
          name: 'Pack Size',
          selectionType: ProductSelectionType.singleSelectWithDefault,
          pricingMode: ProductPricingMode.replaceBase,
          isRequired: true,
          minSelections: 1,
          maxSelections: 1,
          options: [
            ProductConfigOption(id: '750', name: '750 ml', price: 390),
            ProductConfigOption(id: '500', name: '500 ml', price: 280),
            ProductConfigOption(id: '200', name: '200 ml', price: 140, isDefault: true),
          ],
        ),
      ]);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['size'], ['200']);
      expect(
        ProductConfigurationEngine.calculateUnitPrice(280, config, sel),
        140.0,
      );
    });

    test('3. Multiple options without default initialize empty', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'size',
          name: 'Pack Size',
          selectionType: ProductSelectionType.singleSelectNoDefault,
          pricingMode: ProductPricingMode.replaceBase,
          isRequired: true,
          minSelections: 1,
          maxSelections: 1,
          options: [
            ProductConfigOption(id: '250', name: '250 ml', price: 160),
            ProductConfigOption(id: '500', name: '500 ml', price: 280),
          ],
        ),
      ]);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['size'], isEmpty);
    });

    test('4. Optional selection without default initializes empty and allows skipping', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'dressing',
          name: 'Dressing',
          selectionType: ProductSelectionType.singleSelectOptional,
          isRequired: false,
          options: [
            ProductConfigOption(id: 'lemon', name: 'Lemon Herb', price: 20),
            ProductConfigOption(id: 'tahini', name: 'Tahini', price: 30),
          ],
        ),
      ]);
      var sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['dressing'], isEmpty);
      expect(ProductConfigurationEngine.validateSelections(config, sel), isEmpty);

      sel = ProductConfigurationEngine.toggleOption(config, sel, 'dressing', 'lemon');
      expect(sel['dressing'], ['lemon']);
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'dressing', 'lemon');
      expect(sel['dressing'], isEmpty);
    });

    test('5. Required selection without default fails validation until chosen', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'base',
          name: 'Base',
          selectionType: ProductSelectionType.singleSelectNoDefault,
          isRequired: true,
          minSelections: 1,
          maxSelections: 1,
          options: [
            ProductConfigOption(id: 'quinoa', name: 'Quinoa', price: 0),
            ProductConfigOption(id: 'greens', name: 'Greens', price: 0),
          ],
        ),
      ]);
      var sel = ProductConfigurationEngine.initializeSelections(config);
      expect(ProductConfigurationEngine.validateSelections(config, sel), isNotEmpty);

      sel = ProductConfigurationEngine.toggleOption(config, sel, 'base', 'quinoa');
      expect(ProductConfigurationEngine.validateSelections(config, sel), isEmpty);
    });

    test('6. Multi-select with configured defaults selects only configured defaults', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'toppings',
          name: 'Toppings',
          selectionType: ProductSelectionType.multiSelectWithDefaults,
          options: [
            ProductConfigOption(id: 'chia', name: 'Chia', price: 25, isDefault: true),
            ProductConfigOption(id: 'feta', name: 'Feta', price: 45),
            ProductConfigOption(id: 'pumpkin', name: 'Pumpkin Seeds', price: 30, isDefault: true),
          ],
        ),
      ]);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['toppings'], ['chia', 'pumpkin']);
    });

    test('7. Multi-select without defaults initializes empty', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'addons',
          name: 'Add-ons',
          selectionType: ProductSelectionType.multiSelect,
          options: [
            ProductConfigOption(id: 'a1', name: 'Avocado', price: 60),
            ProductConfigOption(id: 'a2', name: 'Paneer', price: 50),
          ],
        ),
      ]);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['addons'], isEmpty);
    });

    test('8. Unavailable default option is never initialized as selected', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'size',
          name: 'Size',
          selectionType: ProductSelectionType.singleSelectWithDefault,
          isRequired: true,
          minSelections: 1,
          maxSelections: 1,
          options: [
            ProductConfigOption(id: 's', name: 'Small', price: 150, isDefault: true, isAvailable: false),
            ProductConfigOption(id: 'm', name: 'Medium', price: 220, isAvailable: true),
          ],
        ),
      ]);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['size'], isEmpty);
    });

    test('9. Invalid multiple defaults in single-select mode are rejected', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'size',
          name: 'Size',
          selectionType: ProductSelectionType.singleSelectWithDefault,
          options: [
            ProductConfigOption(id: 's', name: 'Small', price: 150, isDefault: true),
            ProductConfigOption(id: 'm', name: 'Medium', price: 220, isDefault: true),
          ],
        ),
      ]);
      expect(ProductConfigurationEngine.validateConfiguration(config), isNotEmpty);
      expect(
        () => ProductConfigurationEngine.initializeSelections(config),
        throwsA(isA<ProductConfigurationException>()),
      );
    });

    test('10. Minimum selection validation is enforced', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'toppings',
          name: 'Toppings',
          selectionType: ProductSelectionType.multiSelect,
          isRequired: true,
          minSelections: 2,
          maxSelections: 4,
          options: [
            ProductConfigOption(id: 't1', name: 'T1', price: 10),
            ProductConfigOption(id: 't2', name: 'T2', price: 10),
            ProductConfigOption(id: 't3', name: 'T3', price: 10),
          ],
        ),
      ]);
      var sel = ProductConfigurationEngine.initializeSelections(config);
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'toppings', 't1');
      expect(ProductConfigurationEngine.validateSelections(config, sel), isNotEmpty);
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'toppings', 't2');
      expect(ProductConfigurationEngine.validateSelections(config, sel), isEmpty);
    });

    test('11. Maximum selection validation blocks exceeding maxSelections', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'toppings',
          name: 'Toppings',
          selectionType: ProductSelectionType.multiSelect,
          minSelections: 0,
          maxSelections: 2,
          options: [
            ProductConfigOption(id: 't1', name: 'T1', price: 10),
            ProductConfigOption(id: 't2', name: 'T2', price: 10),
            ProductConfigOption(id: 't3', name: 'T3', price: 10),
          ],
        ),
      ]);
      var sel = ProductConfigurationEngine.initializeSelections(config);
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'toppings', 't1');
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'toppings', 't2');
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'toppings', 't3');
      expect(sel['toppings'], ['t1', 't2']);
    });

    test('12. Price calculation combines REPLACE_BASE and ADD_ON modes accurately', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'size',
          name: 'Size',
          selectionType: ProductSelectionType.singleSelectWithDefault,
          pricingMode: ProductPricingMode.replaceBase,
          options: [
            ProductConfigOption(id: 'reg', name: 'Regular', price: 299, isDefault: true),
            ProductConfigOption(id: 'lg', name: 'Large', price: 399),
          ],
        ),
        ProductOptionGroup(
          id: 'addons',
          name: 'Add-ons',
          selectionType: ProductSelectionType.multiSelect,
          pricingMode: ProductPricingMode.addOn,
          options: [
            ProductConfigOption(id: 'avocado', name: 'Avocado', price: 60),
            ProductConfigOption(id: 'seeds', name: 'Seeds', price: 25),
          ],
        ),
      ]);
      var sel = ProductConfigurationEngine.initializeSelections(config);
      expect(ProductConfigurationEngine.calculateUnitPrice(250, config, sel), 299.0);
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'size', 'lg');
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'addons', 'avocado');
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'addons', 'seeds');
      expect(ProductConfigurationEngine.calculateUnitPrice(250, config, sel), 484.0);
    });

    test('13. Cart item separation keeps distinct configurations separate', () {
      const s1 = {'size': ['200'], 'addons': ['a1']};
      const s2 = {'size': ['500'], 'addons': ['a1']};
      const s3 = {'size': ['200'], 'addons': ['a1', 'a2']};
      final k1 = ProductConfigurationEngine.buildCartItemKey('prod-1', s1);
      final k2 = ProductConfigurationEngine.buildCartItemKey('prod-1', s2);
      final k3 = ProductConfigurationEngine.buildCartItemKey('prod-1', s3);
      expect({k1, k2, k3}.length, 3);
    });

    test('14. Order snapshot preserves selected options and computed unit price', () {
      const config = ProductConfiguration(groups: [
        ProductOptionGroup(
          id: 'size',
          name: 'Size',
          selectionType: ProductSelectionType.singleSelectWithDefault,
          pricingMode: ProductPricingMode.replaceBase,
          options: [
            ProductConfigOption(id: '200', name: '200 ml', value: '200ml', price: 140, isDefault: true),
          ],
        ),
      ]);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      final snap = ProductConfigurationEngine.buildOrderSnapshot(280, config, sel);
      expect(snap['type'], 'CONFIGURED_PRODUCT');
      expect(snap['unitPrice'], 140.0);
      expect((snap['selectedGroups'] as List).length, 1);
    });

    test('15. Existing legacy packSizes metadata maps safely without guessing defaults', () {
      final legacyMeta = {
        'packSizes': [
          {'id': 'p1', 'label': '250 ml', 'quantityValue': 250, 'unit': 'ml', 'price': 160, 'isDefault': false, 'isAvailable': true},
          {'id': 'p2', 'label': '500 ml', 'quantityValue': 500, 'unit': 'ml', 'price': 280, 'isDefault': false, 'isAvailable': true},
        ],
      };
      final config = ProductConfiguration.fromMetadataJson(legacyMeta);
      expect(config.groups.first.selectionType, ProductSelectionType.singleSelectNoDefault);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['pack_size'], isEmpty);
    });

    test('16. Future dynamically created configurationGroups round-trip cleanly', () {
      final dynamicMeta = {
        'configurationGroups': [
          {
            'id': 'wrap_bread',
            'name': 'Wrap Bread',
            'selectionType': 'SINGLE_SELECT_WITH_DEFAULT',
            'pricingMode': 'REPLACE_BASE',
            'isRequired': true,
            'minSelections': 1,
            'maxSelections': 1,
            'displayOrder': 0,
            'options': [
              {'id': 'ww', 'name': 'Whole Wheat', 'value': 'whole_wheat', 'price': 220, 'isDefault': true, 'isAvailable': true, 'displayOrder': 0},
              {'id': 'gf', 'name': 'Gluten Free', 'value': 'gf', 'price': 260, 'isDefault': false, 'isAvailable': true, 'displayOrder': 1},
            ],
          },
        ],
      };
      final config = ProductConfiguration.fromMetadataJson(dynamicMeta);
      final sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['wrap_bread'], ['ww']);
      expect(ProductConfigurationEngine.calculateUnitPrice(220, config, sel), 220.0);
    });
  });
}
