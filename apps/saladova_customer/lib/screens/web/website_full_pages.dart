import 'package:flutter/material.dart';
import '../../models/catalog_item.dart';
import '../../services/website_app_store.dart';
import '../../widgets/web/website_cart_drawer.dart';
import '../../widgets/web/website_page_shell.dart';
import '../byos_stepper_sheet.dart';
import '../subscription/my_subscriptions_landing_view.dart';
import '../subscription/subscription_workflow_view.dart';

/// Dedicated full-page `/subscriptions` Website route (no modal, no popup, no bottom sheet).
/// Connects directly to WebsiteAppStore so direct URL loads and browser refreshes work standalone.
class WebsiteSubscriptionsPage extends StatefulWidget {
  final bool startInWorkflow;

  const WebsiteSubscriptionsPage({
    super.key,
    this.startInWorkflow = false,
  });

  @override
  State<WebsiteSubscriptionsPage> createState() =>
      _WebsiteSubscriptionsPageState();
}

class _WebsiteSubscriptionsPageState extends State<WebsiteSubscriptionsPage> {
  late bool _inWorkflow = widget.startInWorkflow;

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 960;

    return ListenableBuilder(
      listenable: Listenable.merge([store, store.sessionManager]),
      builder: (ctx, _) {
        return WebsitePageShell(
          scrollContent: false,
          includeFooter: false,
          breadcrumbs: [
            const WebsiteBreadcrumbItem(label: 'Meal Subscriptions'),
            if (_inWorkflow)
              const WebsiteBreadcrumbItem(label: 'Plan Builder'),
          ],
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: !_inWorkflow
                  ? MySubscriptionsLandingView(
                      activeSubscriptions: store.activeSubscriptions,
                      isLoading: store.isLoadingSubscriptions,
                      errorMessage: store.subscriptionsError,
                      onRetry: store.loadCustomerSubscriptions,
                      isDesktop: isDesktop,
                      onGetSubscription: () =>
                          setState(() => _inWorkflow = true),
                      onManageSubscription: (subId) {
                        Navigator.of(ctx).pushNamed('/account/subscriptions');
                      },
                    )
                  : SubscriptionWorkflowView(
                      catalogProducts: store.products.isNotEmpty
                          ? store.products
                          : CatalogData.sampleProducts,
                      savedAddresses: store.savedAddresses,
                      selectedAddress: store.selectedDeliveryAddress,
                      onAddNewAddress: store.addNewAddress,
                      activeSubscription: store.activeSubscription,
                      onManageActiveSubscription:
                          store.activeSubscription != null
                              ? () => Navigator.of(ctx)
                                  .pushNamed('/account/subscriptions')
                              : null,
                      onBackToLanding: () =>
                          setState(() => _inWorkflow = false),
                      apiClient: store.apiClient,
                      deliveryConfig: store.deliveryConfig,
                      isDesktop: isDesktop,
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Dedicated full-page `/build-your-own-salad` Website route (no modal, no popup, no bottom sheet).
/// Preserves all existing ingredient categories, dynamic pricing rules, macros, and cart addition.
class WebsiteByosPage extends StatelessWidget {
  const WebsiteByosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;

    return WebsitePageShell(
      scrollContent: false,
      includeFooter: false,
      breadcrumbs: const [
        WebsiteBreadcrumbItem(label: 'Build Your Own Salad'),
      ],
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1140),
          child: ByosStepperSheet(
            isFullPage: true,
            onAddByosToCart: (item) {
              store.addCustomCartItem(item);
            },
            onAfterAddToCart: () => showWebsiteCartOverlay(context),
          ),
        ),
      ),
    );
  }
}
