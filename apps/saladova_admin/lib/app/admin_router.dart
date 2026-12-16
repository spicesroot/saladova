import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/auth/admin_role.dart';
import '../core/auth/admin_session_controller.dart';
import '../core/widgets/admin_state_widgets.dart';
import '../features/access/screens/rbac_audit_screen.dart';
import '../features/auth/screens/admin_login_screen.dart';
import '../features/byos/screens/byos_overview_screen.dart';
import '../features/byos/screens/byos_settings_screen.dart';
import '../features/catalog/screens/customization_addons_screen.dart';
import '../features/catalog/screens/ingredient_library_screen.dart';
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
      final path = state.uri.path;
      final isLoginRoute = path == '/login';

      if (session.isBootstrapping) {
        return null;
      }

      if (!session.isAuthenticated) {
        if (isLoginRoute) return null;
        final target = state.uri.toString();
        if (target.isEmpty || target == '/' || target.startsWith('/login')) {
          return '/login';
        }
        return '/login?redirect=${Uri.encodeQueryComponent(target)}';
      }

      if (isLoginRoute || path == '/') {
        final redirectTarget = state.uri.queryParameters['redirect'];
        if (redirectTarget != null &&
            redirectTarget.startsWith('/') &&
            !redirectTarget.startsWith('/login') &&
            redirectTarget != '/') {
          return redirectTarget;
        }
        return AdminNavSection.dashboard.routePath;
      }

      final role = session.currentRole ?? AdminRoleType.staff;
      if (path == '/catalog/categories') {
        if (!AdminNavSection.products.isAllowedFor(role)) {
          return AdminNavSection.dashboard.routePath;
        }
        final div = state.uri.queryParameters['division'];
        final divQuery = (div == 'FRESH_FOOD' || div == 'NATURAL_PRODUCTS')
            ? div!
            : 'FRESH_FOOD';
        return '/catalog/products?division=$divQuery';
      }
      final normalizedPath = path.startsWith('/catalog/products/') ||
              path.startsWith('/catalog/categories/')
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
                currentLocation: state.uri.toString(),
                onRefreshPressed: () {
                  session.apiClient.invalidateCache();
                  refreshTrigger.value++;
                },
                child: child,
              );
            },
          );
        },
        routes: [
          GoRoute(
            path: AdminNavSection.dashboard.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => DashboardScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.products.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => ProductsListScreen(
                  session: session,
                  refreshToken: token,
                  initialDivision: state.uri.queryParameters['division'],
                  initialCategoryId: state.uri.queryParameters['categoryId'],
                  initialView: state.uri.queryParameters['view'],
                  initialCatSearch: state.uri.queryParameters['catSearch'],
                  initialCatActive: state.uri.queryParameters['catActive'],
                  initialSearch: state.uri.queryParameters['search'],
                  initialProductType: state.uri.queryParameters['productType'],
                  initialIsActive: state.uri.queryParameters['isActive'],
                  initialSortBy: state.uri.queryParameters['sortBy'],
                  initialSortDir: state.uri.queryParameters['sortDir'],
                  initialPage:
                      int.tryParse(state.uri.queryParameters['page'] ?? ''),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/products/new',
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ProductFormScreen(
                session: session,
                initialCategoryId: state.uri.queryParameters['categoryId'],
                initialProductType: state.uri.queryParameters['productType'],
                duplicateFromId: state.uri.queryParameters['duplicateFrom'],
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/products/:id/edit',
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ProductFormScreen(
                session: session,
                productId: state.pathParameters['id'],
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/products/:id',
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => ProductDetailScreen(
                  session: session,
                  productId: state.pathParameters['id']!,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/categories',
            redirect: (_, state) {
              final div = state.uri.queryParameters['division'];
              final divQuery =
                  (div == 'FRESH_FOOD' || div == 'NATURAL_PRODUCTS')
                      ? div!
                      : 'FRESH_FOOD';
              return '/catalog/products?division=$divQuery';
            },
          ),
          GoRoute(
            path: AdminNavSection.pricing.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => PricingScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.addons.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => CustomizationAddOnsScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.ingredientLibrary.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => IngredientLibraryScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/categories/:categoryId/addons',
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => CustomizationAddOnsScreen(
                  session: session,
                  refreshToken: token,
                  categoryId: state.pathParameters['categoryId'],
                  categoryName: state.uri.queryParameters['categoryName'],
                  division: state.uri.queryParameters['division'],
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.websiteSections.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => WebsiteSectionsScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.byos.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => ByosOverviewScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/catalog/byos/categories',
            redirect: (_, __) => '/catalog/ingredient-library',
          ),
          GoRoute(
            path: '/catalog/byos/ingredients',
            redirect: (_, __) => '/catalog/ingredient-library',
          ),
          GoRoute(
            path: '/catalog/byos/settings',
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => ByosSettingsScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.websiteMedia.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => WebsiteMediaScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.customers.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => CustomersScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.orders.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => OrdersScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.kitchen.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => KitchenScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.inventory.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => InventoryScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.suppliers.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => SuppliersScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.delivery.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => DeliveryScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.subscriptions.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => SubscriptionsScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.reports.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => ReportsScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.notifications.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => NotificationsScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
          GoRoute(
            path: AdminNavSection.access.routePath,
            pageBuilder: (_, state) => NoTransitionPage(
              key: state.pageKey,
              child: ValueListenableBuilder<int>(
                valueListenable: refreshTrigger,
                builder: (_, token, __) => RbacAuditScreen(
                  session: session,
                  refreshToken: token,
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
