import 'package:flutter_web_plugins/url_strategy.dart';

/// Enables clean browser path URLs (`/salads`, `/products/:slug`, `/cart`, etc.) on Web.
void configureWebUrlStrategy() {
  usePathUrlStrategy();
}
