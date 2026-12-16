import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/website_section_config.dart';
import '../../services/website_app_store.dart';
import 'website_store_badge_button.dart';

/// Reusable Global Footer rendered consistently across every customer-facing
/// SALADOVA Website page (Homepage and all routed pages via `WebsitePageShell`).
/// Reads its structure, navigation columns, contact details, legal links, and
/// payment badges centrally from [WebsiteFooterConfig] and [WebsiteAppStore].
class WebsiteGlobalFooter extends StatelessWidget {
  final WebsiteFooterConfig? configOverride;
  final bool isLastBottomSection;

  const WebsiteGlobalFooter({
    super.key,
    this.configOverride,
    this.isLastBottomSection = true,
  });

  String _formatPhone(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('+91') &&
        trimmed.length == 13 &&
        !trimmed.contains(' ')) {
      return '+91 ${trimmed.substring(3)}';
    }
    return trimmed;
  }

  void _navigateRoute(BuildContext context, String destination) {
    final dest = destination.trim();
    if (dest.isEmpty) return;
    if (dest.startsWith('http://') ||
        dest.startsWith('https://') ||
        dest.startsWith('mailto:') ||
        dest.startsWith('tel:')) {
      final uri = Uri.tryParse(dest);
      if (uri != null) {
        launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    if (dest == '/') {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (r) => false);
      return;
    }
    Navigator.of(context).pushNamed(dest);
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final cfg = configOverride ?? store.footerConfig;
        if (!cfg.isVisible) return const SizedBox.shrink();

        final width = MediaQuery.sizeOf(ctx).width;
        final isDesktop = width >= 1024;
        final isTablet = width >= 640 && width < 1024;
        final isCompact = width < 640;
        if (isCompact && !cfg.showOnCompactMobile) {
          return const SizedBox.shrink();
        }

        final horizontalPad = isDesktop ? 64.0 : (isTablet ? 32.0 : 20.0);
        final sections = _buildOrderedSections(ctx, cfg, store, isDesktop);
        final theme = cfg.theme;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: theme.backgroundColor,
            border: Border(
              top: BorderSide(color: theme.borderColor, width: 1.0),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            isDesktop ? 56 : 40,
            horizontalPad,
            isLastBottomSection ? (isDesktop ? 132 : 116) : 44,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: cfg.maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isDesktop && sections.isNotEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < sections.length; i++) ...[
                          if (i > 0) const SizedBox(width: 40),
                          Expanded(
                            flex: sections[i].desktopFlex,
                            child: sections[i].child,
                          ),
                        ],
                      ],
                    )
                  else if (isTablet && sections.isNotEmpty)
                    _buildTabletGrid(sections)
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < sections.length; i++) ...[
                          if (i > 0) const SizedBox(height: 28),
                          sections[i].child,
                        ],
                      ],
                    ),

                  SizedBox(height: isDesktop ? 44 : 32),
                  Divider(height: 1, color: theme.borderColor),
                  SizedBox(height: isDesktop ? 24 : 20),

                  _buildBottomStrip(ctx, cfg, isDesktop, isTablet),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabletGrid(List<_FooterSectionSlot> sections) {
    final rows = <List<_FooterSectionSlot>>[];
    for (var i = 0; i < sections.length; i += 2) {
      rows.add(
        sections.sublist(i, (i + 2) > sections.length ? sections.length : i + 2),
      );
    }
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 32),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: rows[r][0].child),
              const SizedBox(width: 32),
              if (rows[r].length > 1)
                Expanded(child: rows[r][1].child)
              else
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ],
      ],
    );
  }

  List<_FooterSectionSlot> _buildOrderedSections(
    BuildContext context,
    WebsiteFooterConfig cfg,
    WebsiteAppStore store,
    bool isDesktop,
  ) {
    final visibleCols = cfg.navigationColumns
        .where((c) => c.isVisible && c.links.any((l) => l.isVisible))
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final colById = {for (final c in visibleCols) c.id: c};

    final slots = <_FooterSectionSlot>[];
    final seen = <String>{};

    void tryAddKey(String key) {
      if (!seen.add(key)) return;
      if (key == 'brand' && cfg.brand.isVisible) {
        slots.add(_FooterSectionSlot(
          desktopFlex: 3,
          child: _buildBrandColumn(context, cfg),
        ));
      } else if (colById.containsKey(key)) {
        final col = colById[key]!;
        slots.add(_FooterSectionSlot(
          desktopFlex: 2,
          child: _buildNavColumn(context, cfg, col),
        ));
      } else if (key == 'contact' && cfg.contact.isVisible) {
        slots.add(_FooterSectionSlot(
          desktopFlex: 3,
          child: _buildContactColumn(context, cfg, store),
        ));
      }
    }

    for (final k in cfg.sectionOrder) {
      tryAddKey(k);
    }
    for (final col in visibleCols) {
      tryAddKey(col.id);
    }
    tryAddKey('brand');
    tryAddKey('contact');

    return slots;
  }

  Widget _buildBrandColumn(BuildContext context, WebsiteFooterConfig cfg) {
    final brand = cfg.brand;
    final theme = cfg.theme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => _navigateRoute(context, '/'),
          child: brand.logoUrl != null && brand.logoUrl!.trim().isNotEmpty
              ? Image.network(
                  brand.logoUrl!,
                  width: 142,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Image.asset(
                    brand.logoAssetPath,
                    width: 142,
                    fit: BoxFit.contain,
                  ),
                )
              : Image.asset(
                  brand.logoAssetPath,
                  width: 142,
                  fit: BoxFit.contain,
                ),
        ),
        if (brand.tagline.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.lavenderLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: theme.accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  brand.tagline,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Text(
            brand.description,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              height: 1.6,
              color: theme.textColor,
            ),
          ),
        ),
        _buildSocialMediaSection(context, cfg),
      ],
    );
  }

  static const Set<String> _allowedSocialPlatforms = {
    'facebook',
    'instagram',
    'youtube',
    'linkedin',
  };

  Widget _buildSocialMediaSection(
    BuildContext context,
    WebsiteFooterConfig cfg,
  ) {
    final contact = cfg.contact;
    if (!contact.showSocialLinks) return const SizedBox.shrink();

    final configured = contact.socialLinks.isEmpty
        ? WebsiteFooterContactConfig.defaultSocialLinks
        : contact.socialLinks;
    final items = configured
        .where((s) =>
            s.isVisible &&
            _allowedSocialPlatforms.contains(s.platform.trim().toLowerCase()))
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    if (items.isEmpty) return const SizedBox.shrink();

    final heading = contact.socialHeading.trim().isNotEmpty
        ? contact.socialHeading.trim()
        : 'Follow Us';

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: cfg.theme.headingColor,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: items
                .map(
                  (link) => _FooterSocialIconButton(
                    link: link,
                    borderColor: cfg.theme.borderColor,
                    onActivate: () => _handleSocialTap(context, link),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  void _handleSocialTap(
    BuildContext context,
    WebsiteFooterSocialLinkConfig link,
  ) {
    final target = link.url.trim();
    if (target.isNotEmpty) {
      _navigateRoute(context, target);
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          '${link.label} profile URL is pending configuration in Admin CMS.',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.brandPurple,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildNavColumn(
    BuildContext context,
    WebsiteFooterConfig cfg,
    WebsiteFooterNavColumnConfig col,
  ) {
    final links = col.links.where((l) => l.isVisible).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final theme = cfg.theme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          col.title.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: theme.headingColor,
          ),
        ),
        const SizedBox(height: 14),
        for (final link in links)
          _FooterHoverLink(
            label: link.label,
            textColor: theme.textColor,
            hoverColor: theme.linkHoverColor,
            onTap: () => _navigateRoute(context, link.route),
          ),
      ],
    );
  }

  Widget _buildContactColumn(
    BuildContext context,
    WebsiteFooterConfig cfg,
    WebsiteAppStore store,
  ) {
    final c = cfg.contact;
    final theme = cfg.theme;
    final phone = (c.supportPhone?.trim().isNotEmpty == true)
        ? c.supportPhone!.trim()
        : (store.supportPhone?.trim());
    final email = (c.supportEmail?.trim().isNotEmpty == true)
        ? c.supportEmail!.trim()
        : (store.supportEmail?.trim());
    final whatsapp = (c.supportWhatsapp?.trim().isNotEmpty == true)
        ? c.supportWhatsapp!.trim()
        : (store.supportWhatsapp?.trim());
    final address = (c.address?.trim().isNotEmpty == true)
        ? c.address!.trim()
        : store.kitchenName.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          c.title.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: theme.headingColor,
          ),
        ),
        const SizedBox(height: 14),
        if (c.showPhone && phone != null && phone.isNotEmpty)
          _FooterContactItem(
            icon: Icons.phone_outlined,
            text: _formatPhone(phone),
            textColor: theme.headingColor,
            hoverColor: theme.linkHoverColor,
            onTap: () => _navigateRoute(context, 'tel:$phone'),
          ),
        if (c.showEmail && email != null && email.isNotEmpty)
          _FooterContactItem(
            icon: Icons.mail_outline_rounded,
            text: email,
            textColor: theme.textColor,
            hoverColor: theme.linkHoverColor,
            onTap: () => _navigateRoute(context, 'mailto:$email'),
          ),
        if (c.showWhatsapp && whatsapp != null && whatsapp.isNotEmpty)
          _FooterContactItem(
            icon: Icons.chat_bubble_outline_rounded,
            text: 'WhatsApp: $whatsapp',
            textColor: theme.textColor,
            hoverColor: theme.linkHoverColor,
            onTap: () => _navigateRoute(context, '/contact'),
          ),
        if (c.showAddress && address.isNotEmpty)
          _FooterContactItem(
            icon: Icons.location_on_outlined,
            text: address,
            textColor: theme.textColor,
            hoverColor: theme.linkHoverColor,
            onTap: null,
          ),
        if (c.showAppDownloadBadges) _buildDownloadAppSection(context, cfg),
      ],
    );
  }

  Widget _buildDownloadAppSection(
    BuildContext context,
    WebsiteFooterConfig cfg,
  ) {
    final c = cfg.contact;
    final playUrl = (c.googlePlayUrl ?? '').trim();
    final appleUrl = (c.appStoreUrl ?? '').trim();

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DOWNLOAD OUR APP',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: cfg.theme.headingColor,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              WebsiteStoreBadgeButton(
                eyebrow: 'GET IT ON',
                storeName: 'Google Play',
                isGooglePlay: true,
                onTap: () => _handleStoreBadgeTap(
                  context,
                  storeLabel: 'Google Play (Android)',
                  url: playUrl,
                ),
              ),
              WebsiteStoreBadgeButton(
                eyebrow: 'Download on the',
                storeName: 'App Store',
                isGooglePlay: false,
                onTap: () => _handleStoreBadgeTap(
                  context,
                  storeLabel: 'App Store (iOS)',
                  url: appleUrl,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _handleStoreBadgeTap(
    BuildContext context, {
    required String storeLabel,
    required String url,
  }) {
    if (url.isNotEmpty) {
      _navigateRoute(context, url);
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          'SALADOVA on $storeLabel is coming soon. Official store listing URL is not yet published.',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.brandPurple,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildBottomStrip(
    BuildContext context,
    WebsiteFooterConfig cfg,
    bool isDesktop,
    bool isTablet,
  ) {
    final bottom = cfg.bottomStrip;
    final theme = cfg.theme;
    final copyright = bottom.resolveCopyrightText(DateTime.now().year);
    final payments = bottom.paymentMethods
        .where((p) => p.isVisible)
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    final leftBlock = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Text(
          copyright,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: theme.textColor,
          ),
        ),
        if (bottom.showTermsLink)
          _FooterInlineLink(
            label: bottom.termsLabel,
            textColor: theme.textColor,
            hoverColor: theme.linkHoverColor,
            onTap: () => _navigateRoute(context, bottom.termsRoute),
          ),
        if (bottom.showPrivacyLink)
          _FooterInlineLink(
            label: bottom.privacyLabel,
            textColor: theme.textColor,
            hoverColor: theme.linkHoverColor,
            onTap: () => _navigateRoute(context, bottom.privacyRoute),
          ),
      ],
    );

    final rightBlock = (bottom.showPaymentMethods && payments.isNotEmpty)
        ? Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: payments
                .map((p) => _PaymentMethodChip(
                      code: p.code,
                      label: p.label,
                      borderColor: theme.borderColor,
                    ))
                .toList(),
          )
        : const SizedBox.shrink();

    if (isDesktop) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(child: leftBlock),
          const SizedBox(width: 24),
          rightBlock,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leftBlock,
        if (bottom.showPaymentMethods && payments.isNotEmpty) ...[
          const SizedBox(height: 16),
          rightBlock,
        ],
      ],
    );
  }
}

class _FooterSectionSlot {
  final int desktopFlex;
  final Widget child;

  const _FooterSectionSlot({
    required this.desktopFlex,
    required this.child,
  });
}

class _FooterHoverLink extends StatefulWidget {
  final String label;
  final Color textColor;
  final Color hoverColor;
  final VoidCallback onTap;

  const _FooterHoverLink({
    required this.label,
    required this.textColor,
    required this.hoverColor,
    required this.onTap,
  });

  @override
  State<_FooterHoverLink> createState() => _FooterHoverLinkState();
}

class _FooterHoverLinkState extends State<_FooterHoverLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Text(
            widget.label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              fontWeight: _hovered ? FontWeight.w600 : FontWeight.w500,
              color: _hovered ? widget.hoverColor : widget.textColor,
              decoration:
                  _hovered ? TextDecoration.underline : TextDecoration.none,
              decorationColor: widget.hoverColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterInlineLink extends StatefulWidget {
  final String label;
  final Color textColor;
  final Color hoverColor;
  final VoidCallback onTap;

  const _FooterInlineLink({
    required this.label,
    required this.textColor,
    required this.hoverColor,
    required this.onTap,
  });

  @override
  State<_FooterInlineLink> createState() => _FooterInlineLinkState();
}

class _FooterInlineLinkState extends State<_FooterInlineLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Text(
            widget.label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _hovered ? widget.hoverColor : widget.textColor,
              decoration:
                  _hovered ? TextDecoration.underline : TextDecoration.none,
              decorationColor: widget.hoverColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterContactItem extends StatefulWidget {
  final IconData icon;
  final String text;
  final Color textColor;
  final Color hoverColor;
  final VoidCallback? onTap;

  const _FooterContactItem({
    required this.icon,
    required this.text,
    required this.textColor,
    required this.hoverColor,
    required this.onTap,
  });

  @override
  State<_FooterContactItem> createState() => _FooterContactItemState();
}

class _FooterContactItemState extends State<_FooterContactItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              widget.icon,
              size: 16,
              color: AppColors.brandPurple,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              widget.text,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13.5,
                height: 1.45,
                fontWeight: _hovered && widget.onTap != null
                    ? FontWeight.w600
                    : FontWeight.w500,
                color: _hovered && widget.onTap != null
                    ? widget.hoverColor
                    : widget.textColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.onTap == null) return content;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(8),
        child: content,
      ),
    );
  }
}

class _PaymentMethodChip extends StatelessWidget {
  final String code;
  final String label;
  final Color borderColor;

  const _PaymentMethodChip({
    required this.code,
    required this.label,
    required this.borderColor,
  });

  IconData _iconFor(String c) {
    switch (c.toUpperCase()) {
      case 'UPI':
        return Icons.qr_code_2_rounded;
      case 'CARD':
        return Icons.credit_card_rounded;
      case 'COD':
      default:
        return Icons.payments_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _iconFor(code),
            size: 14,
            color: AppColors.brandPurple,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }
}

class _SocialBrandStyle {
  final Color brandColor;
  final Color tintBackground;
  final Color tintBorder;
  final Gradient? hoverGradient;

  const _SocialBrandStyle({
    required this.brandColor,
    required this.tintBackground,
    required this.tintBorder,
    this.hoverGradient,
  });

  static _SocialBrandStyle forPlatform(String iconKey) {
    switch (iconKey.trim().toLowerCase()) {
      case 'facebook':
        return const _SocialBrandStyle(
          brandColor: Color(0xFF1877F2),
          tintBackground: Color(0xFFF0F5FF),
          tintBorder: Color(0xFFD6E4FD),
        );
      case 'instagram':
        return const _SocialBrandStyle(
          brandColor: Color(0xFFE1306C),
          tintBackground: Color(0xFFFDF1F6),
          tintBorder: Color(0xFFF7D1DF),
          hoverGradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [
              Color(0xFFF77737),
              Color(0xFFE1306C),
              Color(0xFF833AB4),
            ],
          ),
        );
      case 'youtube':
        return const _SocialBrandStyle(
          brandColor: Color(0xFFFF0000),
          tintBackground: Color(0xFFFFF2F2),
          tintBorder: Color(0xFFFCD6D6),
        );
      case 'linkedin':
      default:
        return const _SocialBrandStyle(
          brandColor: Color(0xFF0A66C2),
          tintBackground: Color(0xFFF0F6FC),
          tintBorder: Color(0xFFD2E3F7),
        );
    }
  }
}

class _FooterSocialIconButton extends StatefulWidget {
  final WebsiteFooterSocialLinkConfig link;
  final Color borderColor;
  final VoidCallback onActivate;

  const _FooterSocialIconButton({
    required this.link,
    required this.borderColor,
    required this.onActivate,
  });

  @override
  State<_FooterSocialIconButton> createState() =>
      _FooterSocialIconButtonState();
}

class _FooterSocialIconButtonState extends State<_FooterSocialIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final style = _SocialBrandStyle.forPlatform(
      widget.link.iconKey.isNotEmpty
          ? widget.link.iconKey
          : widget.link.platform,
    );
    final iconColor = _hovered ? AppColors.pureWhite : style.brandColor;
    final surfaceColor = _hovered ? style.brandColor : style.tintBackground;
    final cutoutColor = _hovered ? style.brandColor : style.tintBackground;
    final scale = _pressed ? 0.94 : (_hovered ? 1.06 : 1.0);

    return Tooltip(
      message: widget.link.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onActivate,
                borderRadius: BorderRadius.circular(12),
                splashColor: style.brandColor.withValues(alpha: 0.18),
                highlightColor: style.brandColor.withValues(alpha: 0.08),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _hovered && style.hoverGradient != null
                        ? null
                        : surfaceColor,
                    gradient: _hovered ? style.hoverGradient : null,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _hovered ? style.brandColor : style.tintBorder,
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_hovered
                                ? style.brandColor
                                : AppColors.brandPurple)
                            .withValues(alpha: _hovered ? 0.28 : 0.06),
                        blurRadius: _hovered ? 14 : 6,
                        offset: Offset(0, _hovered ? 5 : 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CustomPaint(
                        painter: _SocialPlatformIconPainter(
                          platform: widget.link.iconKey.isNotEmpty
                              ? widget.link.iconKey
                              : widget.link.platform,
                          color: iconColor,
                          cutoutColor: cutoutColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SocialPlatformIconPainter extends CustomPainter {
  final String platform;
  final Color color;
  final Color cutoutColor;

  const _SocialPlatformIconPainter({
    required this.platform,
    required this.color,
    required this.cutoutColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 20.0;
    final sy = size.height / 20.0;
    canvas.save();
    canvas.scale(sx, sy);

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (platform.trim().toLowerCase()) {
      case 'facebook':
        final fb = Path()
          ..moveTo(11.35, 18.0)
          ..lineTo(11.35, 10.8)
          ..lineTo(13.78, 10.8)
          ..lineTo(14.15, 8.0)
          ..lineTo(11.35, 8.0)
          ..lineTo(11.35, 6.22)
          ..cubicTo(11.35, 5.41, 11.58, 4.86, 12.74, 4.86)
          ..lineTo(14.23, 4.86)
          ..lineTo(14.23, 2.36)
          ..cubicTo(13.97, 2.32, 13.09, 2.25, 12.06, 2.25)
          ..cubicTo(9.91, 2.25, 8.44, 3.56, 8.44, 5.96)
          ..lineTo(8.44, 8.0)
          ..lineTo(6.0, 8.0)
          ..lineTo(6.0, 10.8)
          ..lineTo(8.44, 10.8)
          ..lineTo(8.44, 18.0)
          ..close();
        canvas.drawPath(fb, fillPaint);
        break;

      case 'instagram':
        final strokePaint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.85;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(2.3, 2.3, 15.4, 15.4),
            const Radius.circular(4.4),
          ),
          strokePaint,
        );
        canvas.drawCircle(const Offset(10.0, 10.0), 3.65, strokePaint);
        canvas.drawCircle(const Offset(14.25, 5.75), 1.08, fillPaint);
        break;

      case 'youtube':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(1.3, 3.6, 17.4, 12.8),
            const Radius.circular(3.8),
          ),
          fillPaint,
        );
        final play = Path()
          ..moveTo(8.35, 7.1)
          ..lineTo(13.35, 10.0)
          ..lineTo(8.35, 12.9)
          ..close();
        canvas.drawPath(
          play,
          Paint()
            ..color = cutoutColor
            ..style = PaintingStyle.fill,
        );
        break;

      case 'linkedin':
      default:
        // 'i' dot
        canvas.drawCircle(const Offset(4.45, 4.55), 1.5, fillPaint);
        // 'i' stem
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.15, 7.45, 2.6, 9.4),
            const Radius.circular(0.45),
          ),
          fillPaint,
        );
        // 'n' connected body + rounded shoulder
        final ln = Path()
          ..moveTo(7.7, 7.45)
          ..lineTo(10.2, 7.45)
          ..lineTo(10.2, 8.75)
          ..lineTo(10.24, 8.75)
          ..cubicTo(10.75, 7.82, 11.78, 7.2, 13.15, 7.2)
          ..cubicTo(15.65, 7.2, 16.9, 8.78, 16.9, 11.48)
          ..lineTo(16.9, 16.85)
          ..lineTo(14.3, 16.85)
          ..lineTo(14.3, 11.95)
          ..cubicTo(14.3, 10.62, 13.84, 9.75, 12.64, 9.75)
          ..cubicTo(11.34, 9.75, 10.3, 10.65, 10.3, 12.05)
          ..lineTo(10.3, 16.85)
          ..lineTo(7.7, 16.85)
          ..close();
        canvas.drawPath(ln, fillPaint);
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SocialPlatformIconPainter oldDelegate) =>
      oldDelegate.platform != platform ||
      oldDelegate.color != color ||
      oldDelegate.cutoutColor != cutoutColor;
}
