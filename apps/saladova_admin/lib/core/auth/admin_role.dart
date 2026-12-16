enum AdminRoleType {
  ownerAdmin,
  staff;

  static AdminRoleType fromServerRole(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized == 'owner/admin' || normalized == 'super admin') {
      return AdminRoleType.ownerAdmin;
    }
    return AdminRoleType.staff;
  }

  String get displayLabel =>
      this == AdminRoleType.ownerAdmin ? 'Owner/Admin' : 'Staff';

  bool get isOwnerAdmin => this == AdminRoleType.ownerAdmin;
}

enum AdminNavSection {
  dashboard('/dashboard', 'Operations Dashboard', 'OVERVIEW'),
  reports('/reports', 'Reports & Analytics', 'OVERVIEW'),
  products('/catalog/products', 'Products', 'PRODUCTS & CATALOG'),
  pricing('/catalog/pricing', 'Pricing', 'PRODUCTS & CATALOG'),
  addons('/catalog/addons', 'Customize Your Salad', 'PRODUCTS & CATALOG'),
  ingredientLibrary('/catalog/ingredient-library', 'Ingredients & Toppings', 'PRODUCTS & CATALOG'),
  byos('/catalog/byos', 'Build Your Own Salad', 'PRODUCTS & CATALOG'),
  websiteMedia('/catalog/website-media', 'Hero Banners', 'WEBSITE CONTENT'),
  websiteSections('/catalog/website-sections', 'Main Category Sections', 'WEBSITE CONTENT'),
  customers('/customers', 'Customer Directory', 'CUSTOMERS & SALES'),
  orders('/orders', 'Orders & Fulfilment', 'CUSTOMERS & SALES'),
  subscriptions('/subscriptions', 'Subscription Engine', 'CUSTOMERS & SALES'),
  kitchen('/kitchen', 'Kitchen & Daily Batches', 'KITCHEN & LOGISTICS'),
  inventory('/inventory', 'Inventory & Stock Alerts', 'KITCHEN & LOGISTICS'),
  suppliers('/suppliers', 'Suppliers & Purchase Orders', 'KITCHEN & LOGISTICS'),
  delivery('/delivery', 'Delivery Fleet Management', 'KITCHEN & LOGISTICS'),
  notifications('/notifications', 'Notification Templates', 'GOVERNANCE'),
  access('/access', 'Admin Users & Audit Logs', 'GOVERNANCE');

  const AdminNavSection(this.routePath, this.title, this.groupLabel);

  final String routePath;
  final String title;
  final String groupLabel;

  bool isAllowedFor(AdminRoleType role) {
    if (role.isOwnerAdmin) return true;
    return switch (this) {
      AdminNavSection.dashboard ||
      AdminNavSection.customers ||
      AdminNavSection.orders ||
      AdminNavSection.kitchen ||
      AdminNavSection.inventory ||
      AdminNavSection.delivery =>
        true,
      AdminNavSection.reports ||
      AdminNavSection.products ||
      AdminNavSection.pricing ||
      AdminNavSection.addons ||
      AdminNavSection.ingredientLibrary ||
      AdminNavSection.byos ||
      AdminNavSection.websiteMedia ||
      AdminNavSection.websiteSections ||
      AdminNavSection.subscriptions ||
      AdminNavSection.suppliers ||
      AdminNavSection.notifications ||
      AdminNavSection.access =>
        false,
    };
  }

  static AdminNavSection? fromPath(String path) {
    for (final s in values) {
      if (path == s.routePath || path.startsWith('${s.routePath}/')) {
        return s;
      }
    }
    return null;
  }
}
