import 'dart:collection';

enum ProductSelectionType {
  singleOption('SINGLE_OPTION'),
  singleSelectWithDefault('SINGLE_SELECT_WITH_DEFAULT'),
  singleSelectNoDefault('SINGLE_SELECT_NO_DEFAULT'),
  singleSelectOptional('SINGLE_SELECT_OPTIONAL'),
  multiSelect('MULTI_SELECT'),
  multiSelectWithDefaults('MULTI_SELECT_WITH_DEFAULTS');

  final String wireName;
  const ProductSelectionType(this.wireName);

  bool get isSingleSelect =>
      this == singleOption ||
      this == singleSelectWithDefault ||
      this == singleSelectNoDefault ||
      this == singleSelectOptional;

  bool get isMultiSelect => !isSingleSelect;

  static ProductSelectionType fromWire(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    for (final v in values) {
      if (v.wireName == norm) return v;
    }
    return ProductSelectionType.singleSelectNoDefault;
  }
}

enum ProductPricingMode {
  replaceBase('REPLACE_BASE'),
  addOn('ADD_ON');

  final String wireName;
  const ProductPricingMode(this.wireName);

  static ProductPricingMode fromWire(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    if (norm == 'REPLACE_BASE') return ProductPricingMode.replaceBase;
    return ProductPricingMode.addOn;
  }
}

class ProductConfigurationException implements Exception {
  final String message;
  const ProductConfigurationException(this.message);

  @override
  String toString() => 'ProductConfigurationException: $message';
}

class ProductConfigOption {
  final String id;
  final String name;
  final String value;
  final double price;
  final bool isAvailable;
  final bool isDefault;
  final int displayOrder;

  const ProductConfigOption({
    required this.id,
    required this.name,
    this.value = '',
    this.price = 0.0,
    this.isAvailable = true,
    this.isDefault = false,
    this.displayOrder = 0,
  });

  factory ProductConfigOption.fromJson(Map<String, dynamic> json, [int index = 0]) {
    final id = (json['id'] ?? 'opt-$index').toString().trim();
    final name = (json['name'] ?? json['label'] ?? '').toString().trim();
    final value = (json['value'] ?? name).toString().trim();
    return ProductConfigOption(
      id: id.isEmpty ? 'opt-$index' : id,
      name: name,
      value: value,
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      isAvailable: json['isAvailable'] != false,
      isDefault: json['isDefault'] == true,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? index,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'value': value,
        'price': price,
        'isAvailable': isAvailable,
        'isDefault': isDefault,
        'displayOrder': displayOrder,
      };
}

class ProductOptionGroup {
  final String id;
  final String name;
  final ProductSelectionType selectionType;
  final ProductPricingMode pricingMode;
  final bool isRequired;
  final int minSelections;
  final int? maxSelections;
  final int displayOrder;
  final List<ProductConfigOption> options;

  const ProductOptionGroup({
    required this.id,
    required this.name,
    required this.selectionType,
    this.pricingMode = ProductPricingMode.addOn,
    this.isRequired = false,
    this.minSelections = 0,
    this.maxSelections,
    this.displayOrder = 0,
    required this.options,
  });

  List<ProductConfigOption> get sortedOptions {
    final copy = List<ProductConfigOption>.from(options);
    copy.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return copy;
  }

  factory ProductOptionGroup.fromJson(Map<String, dynamic> json, [int index = 0]) {
    final rawOpts = (json['options'] as List<dynamic>?) ?? const [];
    final parsedOpts = <ProductConfigOption>[];
    for (var i = 0; i < rawOpts.length; i++) {
      final item = rawOpts[i];
      if (item is Map<String, dynamic>) {
        parsedOpts.add(ProductConfigOption.fromJson(item, i));
      }
    }
    parsedOpts.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    final selType =
        ProductSelectionType.fromWire(json['selectionType']?.toString());
    final explicitReq = json['isRequired'];
    final isRequired = explicitReq is bool
        ? explicitReq
        : (selType == ProductSelectionType.singleOption ||
            selType == ProductSelectionType.singleSelectWithDefault ||
            selType == ProductSelectionType.singleSelectNoDefault);

    return ProductOptionGroup(
      id: (json['id'] ?? 'group-$index').toString().trim(),
      name: (json['name'] ?? 'Options').toString().trim(),
      selectionType: selType,
      pricingMode: ProductPricingMode.fromWire(json['pricingMode']?.toString()),
      isRequired: isRequired,
      minSelections: (json['minSelections'] as num?)?.toInt() ??
          (isRequired && selType.isSingleSelect ? 1 : 0),
      maxSelections: (json['maxSelections'] as num?)?.toInt() ??
          (selType.isSingleSelect ? 1 : null),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? index,
      options: parsedOpts,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'selectionType': selectionType.wireName,
        'pricingMode': pricingMode.wireName,
        'isRequired': isRequired,
        'minSelections': minSelections,
        if (maxSelections != null) 'maxSelections': maxSelections,
        'displayOrder': displayOrder,
        'options': options.map((o) => o.toJson()).toList(),
      };
}

class ProductConfiguration {
  final List<ProductOptionGroup> groups;

  const ProductConfiguration({this.groups = const []});

  bool get isEmpty => groups.isEmpty;

  List<ProductOptionGroup> get sortedGroups {
    final copy = List<ProductOptionGroup>.from(groups);
    copy.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return copy;
  }

  /// Parses `metadataJson['configurationGroups']` or maps legacy `packSizes`
  /// safely without inventing defaults when none were explicitly configured.
  factory ProductConfiguration.fromMetadataJson(Map<String, dynamic>? meta) {
    if (meta == null || meta.isEmpty) {
      return const ProductConfiguration();
    }

    final rawGroups = meta['configurationGroups'];
    if (rawGroups is List && rawGroups.isNotEmpty) {
      final parsed = <ProductOptionGroup>[];
      for (var i = 0; i < rawGroups.length; i++) {
        final g = rawGroups[i];
        if (g is Map<String, dynamic>) {
          parsed.add(ProductOptionGroup.fromJson(g, i));
        }
      }
      parsed.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      return ProductConfiguration(groups: parsed);
    }

    // Legacy backward-compatibility mapping for existing packSizes
    final rawPacks = meta['packSizes'];
    if (rawPacks is List && rawPacks.isNotEmpty) {
      final opts = <ProductConfigOption>[];
      for (var i = 0; i < rawPacks.length; i++) {
        final raw = rawPacks[i];
        if (raw is Map<String, dynamic>) {
          opts.add(
            ProductConfigOption(
              id: (raw['id'] ?? 'pack-$i').toString(),
              name: (raw['label'] ?? '').toString(),
              value: '${raw['quantityValue'] ?? ''} ${raw['unit'] ?? ''}'.trim(),
              price: double.tryParse(raw['price']?.toString() ?? '0') ?? 0.0,
              isAvailable: raw['isAvailable'] != false,
              isDefault: raw['isDefault'] == true,
              displayOrder: i,
            ),
          );
        }
      }
      if (opts.isNotEmpty) {
        final availableCount = opts.where((o) => o.isAvailable).length;
        final defaultCount = opts.where((o) => o.isAvailable && o.isDefault).length;
        final selType = availableCount == 1
            ? ProductSelectionType.singleOption
            : defaultCount == 1
                ? ProductSelectionType.singleSelectWithDefault
                : ProductSelectionType.singleSelectNoDefault;
        return ProductConfiguration(
          groups: [
            ProductOptionGroup(
              id: 'pack_size',
              name: 'Pack Size',
              selectionType: selType,
              pricingMode: ProductPricingMode.replaceBase,
              isRequired: true,
              minSelections: 1,
              maxSelections: 1,
              displayOrder: 0,
              options: opts,
            ),
          ],
        );
      }
    }

    return const ProductConfiguration();
  }
}

class ProductConfigurationEngine {
  const ProductConfigurationEngine._();

  /// Validates an Admin-authored configuration before saving.
  static List<String> validateConfiguration(ProductConfiguration config) {
    final errors = <String>[];
    for (final g in config.sortedGroups) {
      if (g.name.trim().isEmpty) {
        errors.add('Option group "${g.id}" must have a name.');
      }
      final defaults = g.options.where((o) => o.isDefault).toList();
      if (g.selectionType.isSingleSelect && defaults.length > 1) {
        errors.add(
          'Single-select group "${g.name}" cannot have multiple default options (${defaults.length} configured).',
        );
      }
      if (g.selectionType == ProductSelectionType.singleSelectWithDefault &&
          defaults.isEmpty) {
        errors.add(
          'Group "${g.name}" uses SINGLE_SELECT_WITH_DEFAULT and requires one default option.',
        );
      }
      if (g.maxSelections != null && g.minSelections > g.maxSelections!) {
        errors.add(
          'Group "${g.name}" has minSelections (${g.minSelections}) > maxSelections (${g.maxSelections}).',
        );
      }
      final availableCount = g.options.where((o) => o.isAvailable).length;
      if (g.isRequired && g.minSelections > availableCount) {
        errors.add(
          'Group "${g.name}" requires ${g.minSelections} selection(s) but only $availableCount available option(s) exist.',
        );
      }
    }
    return errors;
  }

  /// Initializes customer selections strictly according to configured rules.
  /// Throws [ProductConfigurationException] if single-select has >1 defaults.
  static Map<String, List<String>> initializeSelections(
    ProductConfiguration config,
  ) {
    final result = <String, List<String>>{};
    for (final group in config.sortedGroups) {
      final options = group.sortedOptions;
      final available = options.where((o) => o.isAvailable).toList();
      final allDefaults = options.where((o) => o.isDefault).toList();

      if (group.selectionType.isSingleSelect && allDefaults.length > 1) {
        throw ProductConfigurationException(
          'Invalid configuration for "${group.name}": multiple defaults in single-select mode.',
        );
      }

      switch (group.selectionType) {
        case ProductSelectionType.singleOption:
          result[group.id] =
              available.length == 1 ? [available.first.id] : <String>[];
          break;
        case ProductSelectionType.singleSelectWithDefault:
          final validDefault = available.where((o) => o.isDefault).toList();
          result[group.id] =
              validDefault.length == 1 ? [validDefault.first.id] : <String>[];
          break;
        case ProductSelectionType.singleSelectNoDefault:
        case ProductSelectionType.singleSelectOptional:
        case ProductSelectionType.multiSelect:
          result[group.id] = <String>[];
          break;
        case ProductSelectionType.multiSelectWithDefaults:
          var picked = available
              .where((o) => o.isDefault)
              .map((o) => o.id)
              .toList();
          if (group.maxSelections != null &&
              picked.length > group.maxSelections!) {
            picked = picked.take(group.maxSelections!).toList();
          }
          result[group.id] = picked;
          break;
      }
    }
    return UnmodifiableMapView(
      result.map((k, v) => MapEntry(k, List<String>.unmodifiable(v))),
    );
  }

  static Map<String, List<String>> toggleOption(
    ProductConfiguration config,
    Map<String, List<String>> current,
    String groupId,
    String optionId,
  ) {
    final group = config.groups.where((g) => g.id == groupId).firstOrNull;
    if (group == null) return current;
    final option = group.options.where((o) => o.id == optionId).firstOrNull;
    if (option == null || !option.isAvailable) return current;

    final next = <String, List<String>>{
      for (final e in current.entries) e.key: List<String>.from(e.value),
    };
    final selected = next[groupId] ?? <String>[];

    if (group.selectionType.isSingleSelect) {
      if (selected.contains(optionId)) {
        if (group.selectionType == ProductSelectionType.singleSelectOptional ||
            !group.isRequired) {
          next[groupId] = <String>[];
        }
      } else {
        next[groupId] = <String>[optionId];
      }
    } else {
      if (selected.contains(optionId)) {
        selected.remove(optionId);
      } else {
        if (group.maxSelections != null &&
            selected.length >= group.maxSelections!) {
          return current;
        }
        selected.add(optionId);
      }
      next[groupId] = selected;
    }

    return UnmodifiableMapView(
      next.map((k, v) => MapEntry(k, List<String>.unmodifiable(v))),
    );
  }

  static List<String> validateSelections(
    ProductConfiguration config,
    Map<String, List<String>> selections,
  ) {
    final errors = <String>[];
    for (final group in config.sortedGroups) {
      final selectedIds = selections[group.id] ?? const <String>[];
      for (final sid in selectedIds) {
        final opt = group.options.where((o) => o.id == sid).firstOrNull;
        if (opt == null || !opt.isAvailable) {
          errors.add('Selected option "$sid" in "${group.name}" is unavailable.');
        }
      }

      final effectiveMin = group.isRequired
          ? (group.minSelections > 0 ? group.minSelections : 1)
          : group.minSelections;
      if (selectedIds.length < effectiveMin) {
        errors.add(
          effectiveMin == 1
              ? 'Please select an option for ${group.name}.'
              : 'Please select at least $effectiveMin options for ${group.name}.',
        );
      }
      if (group.maxSelections != null &&
          selectedIds.length > group.maxSelections!) {
        errors.add(
          'You can select at most ${group.maxSelections} option(s) for ${group.name}.',
        );
      }
    }
    return errors;
  }

  static double calculateUnitPrice(
    double basePrice,
    ProductConfiguration config,
    Map<String, List<String>> selections,
  ) {
    var effectiveBase = basePrice;
    var addOnTotal = 0.0;

    for (final group in config.sortedGroups) {
      final selectedIds = selections[group.id] ?? const <String>[];
      if (selectedIds.isEmpty) continue;
      for (final sid in selectedIds) {
        final opt = group.options.where((o) => o.id == sid).firstOrNull;
        if (opt == null || !opt.isAvailable) continue;
        if (group.pricingMode == ProductPricingMode.replaceBase) {
          effectiveBase = opt.price;
        } else {
          addOnTotal += opt.price;
        }
      }
    }

    return double.parse((effectiveBase + addOnTotal).toStringAsFixed(2));
  }

  static String buildCartItemKey(
    String productId,
    Map<String, List<String>> selections,
  ) {
    final parts = <String>[];
    final groupIds = selections.keys.toList()..sort();
    for (final gid in groupIds) {
      final optIds = List<String>.from(selections[gid] ?? const [])..sort();
      if (optIds.isNotEmpty) {
        parts.add('$gid=${optIds.join(",")}');
      }
    }
    if (parts.isEmpty) return productId;
    return '$productId|${parts.join(";")}';
  }

  static Map<String, dynamic> buildOrderSnapshot(
    double basePrice,
    ProductConfiguration config,
    Map<String, List<String>> selections,
  ) {
    final selectedGroups = <Map<String, dynamic>>[];
    for (final group in config.sortedGroups) {
      final selectedIds = selections[group.id] ?? const <String>[];
      if (selectedIds.isEmpty) continue;
      final selectedOpts = <Map<String, dynamic>>[];
      for (final sid in selectedIds) {
        final opt = group.options.where((o) => o.id == sid).firstOrNull;
        if (opt != null) {
          selectedOpts.add({
            'id': opt.id,
            'name': opt.name,
            'value': opt.value,
            'price': opt.price,
          });
        }
      }
      if (selectedOpts.isNotEmpty) {
        selectedGroups.add({
          'groupId': group.id,
          'groupName': group.name,
          'selectionType': group.selectionType.wireName,
          'pricingMode': group.pricingMode.wireName,
          'selectedOptions': selectedOpts,
        });
      }
    }

    return {
      'type': 'CONFIGURED_PRODUCT',
      'unitPrice': calculateUnitPrice(basePrice, config, selections),
      'selectedGroups': selectedGroups,
    };
  }
}
