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
  coupons('/catalog/coupons', 'Coupons & Discounts', 'CUSTOMERS & SALES'),
  websiteMedia('/catalog/website-media', 'Hero & Promo Banners', 'WEBSITE CONTENT'),
  websiteSections('/catalog/website-sections', 'Homepage Sections', 'WEBSITE CONTENT'),
  customers('/customers', 'Customer Directory', 'CUSTOMERS & SALES'),
  orders('/orders', 'Orders & Shipments', 'CUSTOMERS & SALES'),
  inventory('/inventory', 'Inventory & Stock Alerts', 'INVENTORY & LOGISTICS'),
  suppliers('/suppliers', 'Suppliers & Purchase Orders', 'INVENTORY & LOGISTICS'),
  shipping('/shipping', 'Shipping & Zones', 'INVENTORY & LOGISTICS'),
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
      AdminNavSection.inventory ||
      AdminNavSection.shipping =>
        true,
      AdminNavSection.reports ||
      AdminNavSection.products ||
      AdminNavSection.pricing ||
      AdminNavSection.coupons ||
      AdminNavSection.websiteMedia ||
      AdminNavSection.websiteSections ||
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
