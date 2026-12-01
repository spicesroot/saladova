import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/auth/admin_role.dart';
import '../core/auth/admin_session_controller.dart';
import '../core/widgets/admin_state_widgets.dart';
import '../features/access/screens/rbac_audit_screen.dart';
import '../features/auth/screens/admin_login_screen.dart';
import '../features/byos/screens/byos_categories_screen.dart';
import '../features/byos/screens/byos_ingredients_screen.dart';
import '../features/byos/screens/byos_overview_screen.dart';
import '../features/byos/screens/byos_settings_screen.dart';
import '../features/catalog/screens/categories_screen.dart';
import '../features/catalog/screens/customization_addons_screen.dart';
import '../features/catalog/screens/pricing_screen.dart';
import '../features/catalog/screens/product_detail_screen.dart';
import '../features/catalog/screens/product_form_screen.dart';
import '../features/catalog/screens/products_list_screen.dart';
import '../features/catalog/screens/website_media_screen.dart';
import '../features/catalog/screens/website_sections_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/operations/screens/operations_screens.dart';
import 'admin_shell.dart';

GoRouter buildAdminRouter({
  required AdminSessionController session,
  required ValueNotifier<int> refreshTrigger,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  final shellNavigatorKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AdminNavSection.dashboard.routePath,
    refreshListenable: session,
    redirect: (context, state) {
      if (session.isBootstrapping) {
        return null;
      }

      final path = state.uri.path;
      final isLoginRoute = path == '/login';

      if (!session.isAuthenticated) {
        return isLoginRoute ? null : '/login';
      }

      if (isLoginRoute || path == '/') {
        return AdminNavSection.dashboard.routePath;
      }

      final role = session.currentRole ?? AdminRoleType.staff;
      final normalizedPath = path.startsWith('/catalog/products/')
          ? AdminNavSection.products.routePath
          : path.startsWith('/catalog/byos/')
              ? AdminNavSection.byos.routePath
              : path;
      final section = AdminNavSection.fromPath(normalizedPath);
      if (section == null || !section.isAllowedFor(role)) {
        return AdminNavSection.dashboard.routePath;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) {
          return ListenableBuilder(
            listenable: session,
            builder: (context, _) {
              if (session.isBootstrapping) {
                return const Scaffold(
                  body: AdminLoadingView(label: 'Restoring Admin session...'),
                );
              }
              return AdminLoginScreen(session: session);
            },
          );
        },
      ),
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) {
          return ListenableBuilder(
            listenable: session,
            builder: (context, _) {
              if (session.isBootstrapping) {
                return const Scaffold(
                  body: AdminLoadingView(label: 'Restoring Admin session...'),
                );
              }
              return AdminShell(
                session: session,
                currentPath: state.uri.path,
                onRefreshPressed: () => refreshTrigger.value++,
                child: child,
              );
            },
          );
        },
        routes: [
          GoRoute(
            path: AdminNavSection.dashboard.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => DashboardScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.products.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => ProductsListScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/products/new',
            builder: (_, __) => ProductFormScreen(
              session: session,
            ),
          ),
          GoRoute(
            path: '/catalog/products/:id/edit',
            builder: (_, state) => ProductFormScreen(
              session: session,
              productId: state.pathParameters['id'],
            ),
          ),
          GoRoute(
            path: '/catalog/products/:id',
            builder: (_, state) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => ProductDetailScreen(
                session: session,
                productId: state.pathParameters['id']!,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.categories.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => CategoriesScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.pricing.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => PricingScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.addons.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => CustomizationAddOnsScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.websiteSections.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => WebsiteSectionsScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.byos.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => ByosOverviewScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/byos/categories',
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => ByosCategoriesScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/byos/ingredients',
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => ByosIngredientsScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/byos/settings',
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => ByosSettingsScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.websiteMedia.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => WebsiteMediaScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.customers.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => CustomersScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.orders.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => OrdersScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.kitchen.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => KitchenScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.inventory.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => InventoryScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.suppliers.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => SuppliersScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.delivery.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => DeliveryScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.subscriptions.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => SubscriptionsScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.reports.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => ReportsScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.notifications.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => NotificationsScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.access.routePath,
            builder: (_, __) => ValueListenableBuilder<int>(
              valueListenable: refreshTrigger,
              builder: (_, token, __) => RbacAuditScreen(
                session: session,
                refreshToken: token,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
