import 'package:flutter/material.dart';
import 'website_account_and_info_pages.dart';
import 'website_byos_page.dart';
import 'website_catalog_pages.dart';
import 'website_commerce_pages.dart';
import 'website_product_detail_page.dart';
import 'website_subscriptions_page.dart';

/// Centralized Website URL Router supporting clean paths, dynamic params
/// (`/products/:slug`, `/orders/:id`), browser Back/Forward, direct URL refresh,
/// and branded 404 Not Found handling.
class WebsiteRouter {
  WebsiteRouter._();

  static Route<dynamic> generateRoute(
    RouteSettings settings, {
    required WidgetBuilder homeBuilder,
  }) {
    final rawName = (settings.name ?? '/').trim();
    final normalizedRaw = rawName.startsWith('/#/')
        ? rawName.substring(2)
        : (rawName.startsWith('#/') ? rawName.substring(1) : rawName);
    final uri = Uri.tryParse(normalizedRaw.isEmpty ? '/' : normalizedRaw) ??
        Uri(path: '/');
    var path = uri.path.isEmpty ? '/' : uri.path;
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }

    MaterialPageRoute<void> page(Widget child) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => child,
        );

    switch (path) {
      case '/':
      case '/home':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: homeBuilder,
        );

      // Categories
      case '/salads':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/salads'),
          categoryCode: 'SALADS',
          routeName: '/salads',
        ));
      case '/beverages':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/beverages'),
          categoryCode: 'BEVERAGES',
          routeName: '/beverages',
        ));
      case '/sandwiches':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/sandwiches'),
          categoryCode: 'SANDWICHES',
          routeName: '/sandwiches',
        ));
      case '/natural-products':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/natural-products'),
          categoryCode: 'NATURAL_ALL',
          routeName: '/natural-products',
        ));
      case '/natural-products/vinegar':
      case '/vinegar':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/natural-products/vinegar'),
          categoryCode: 'VINEGAR',
          routeName: '/natural-products/vinegar',
        ));
      case '/natural-products/spices':
      case '/spices':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/natural-products/spices'),
          categoryCode: 'SPICES',
          routeName: '/natural-products/spices',
        ));
      case '/natural-products/sauce':
      case '/sauce':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/natural-products/sauce'),
          categoryCode: 'SAUCE',
          routeName: '/natural-products/sauce',
        ));
      case '/natural-products/oil':
      case '/oil':
        return page(const WebsiteCategoryPage(
          key: ValueKey('/natural-products/oil'),
          categoryCode: 'OIL',
          routeName: '/natural-products/oil',
        ));

      // Dedicated Experiences
      case '/subscriptions':
        return page(const WebsiteSubscriptionsPage());
      case '/build-your-own-salad':
        return page(const WebsiteByosPage());

      // Cart, Checkout & Login
      case '/cart':
        return page(const WebsiteCartPage());
      case '/checkout':
        return page(const WebsiteCheckoutPage());
      case '/login':
        return page(WebsiteLoginPage(
          redirectRoute: uri.queryParameters['redirect'],
        ));

      // Account Workspace Pages
      case '/account':
        return page(const WebsiteAccountPage(activeSection: 'overview'));
      case '/account/profile':
        return page(const WebsiteAccountPage(activeSection: 'profile'));
      case '/account/subscriptions':
        return page(const WebsiteAccountPage(activeSection: 'subscriptions'));
      case '/account/orders':
        return page(const WebsiteAccountPage(activeSection: 'orders'));
      case '/account/addresses':
        return page(const WebsiteAccountPage(activeSection: 'addresses'));
      case '/account/saved-products':
        return page(const WebsiteAccountPage(activeSection: 'saved'));

      // Legal & Info Pages
      case '/terms':
      case '/terms-of-use':
      case '/terms-and-conditions':
        return page(const WebsiteLegalInfoPage(privacyFocused: false));
      case '/privacy':
      case '/privacy-policy':
        return page(const WebsiteLegalInfoPage(privacyFocused: true));
      case '/contact':
      case '/contact-us':
        return page(const WebsiteContactPage());
    }

    // Dynamic Natural Category: `/natural-products/:code`
    if (path.startsWith('/natural-products/')) {
      final code = path.substring('/natural-products/'.length);
      if (code.isNotEmpty) {
        return page(WebsiteCategoryPage(
          key: ValueKey(path),
          categoryCode: Uri.decodeComponent(code).toUpperCase(),
          routeName: path,
        ));
      }
    }

    // Dynamic Fresh/Catalog Category: `/catalog/:code`
    if (path.startsWith('/catalog/')) {
      final code = path.substring('/catalog/'.length);
      if (code.isNotEmpty) {
        return page(WebsiteCategoryPage(
          key: ValueKey(path),
          categoryCode: Uri.decodeComponent(code).toUpperCase(),
          routeName: path,
        ));
      }
    }

    // Dynamic Product Detail: `/products/:slug`
    if (path.startsWith('/products/')) {
      final slug = path.substring('/products/'.length);
      if (slug.isNotEmpty) {
        return page(WebsiteProductDetailPage(slug: slug));
      }
    }

    // Dynamic Order Details: `/orders/:id`
    if (path.startsWith('/orders/')) {
      final orderId = path.substring('/orders/'.length);
      if (orderId.isNotEmpty) {
        return page(WebsiteOrderDetailsPage(orderId: Uri.decodeComponent(orderId)));
      }
    }

    return page(WebsiteNotFoundPage(requestedPath: rawName));
  }
}
