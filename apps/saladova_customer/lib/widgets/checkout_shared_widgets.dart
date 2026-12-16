import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

/// Shared SALADOVA Checkout Section Card matching Subscription Checkout styling.
class CheckoutSectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const CheckoutSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandPurple,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Unified SALADOVA Checkout Text Field shared identically across Regular Checkout
/// and Subscription Checkout (forms, address modal, receiver details, instructions).
class CheckoutFormField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool enabled;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final TextCapitalization textCapitalization;
  final Widget? suffixIcon;

  const CheckoutFormField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.enabled = true,
    this.validator,
    this.onChanged,
    this.textCapitalization = TextCapitalization.none,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      enabled: enabled,
      validator: validator,
      onChanged: onChanged,
      textCapitalization: textCapitalization,
      style: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: enabled ? AppColors.darkCharcoal : AppColors.textMuted,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          color: AppColors.textMuted,
        ),
        hintStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          color: Color(0xFFB5AEC2),
        ),
        errorStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.coral,
        ),
        suffixIcon: suffixIcon,
        isDense: true,
        filled: !enabled,
        fillColor: const Color(0xFFF7F5FA),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AppColors.brandPurple,
            width: 1.4,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.coral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AppColors.coral,
            width: 1.4,
          ),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFEAE5F2)),
        ),
      ),
    );
  }
}

/// Shared Selectable Option / Radio Card across Address selection, Delivery Preference,
/// Time Slots, and Payment Options in Checkout.
class CheckoutSelectionCard extends StatelessWidget {
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback? onTap;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const CheckoutSelectionCard({
    super.key,
    required this.isSelected,
    this.isEnabled = true,
    this.onTap,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = !isEnabled
        ? const Color(0xFFF8F6FA)
        : (isSelected
            ? AppColors.brandPurple.withValues(alpha: 0.04)
            : AppColors.pureWhite);
    final borderColor = !isEnabled
        ? const Color(0xFFEAE5F2)
        : (isSelected ? AppColors.selectedBorder : AppColors.borderSubtle);

    return InkWell(
      onTap: isEnabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: isSelected && isEnabled ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                !isEnabled
                    ? Icons.block_rounded
                    : (isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded),
                size: 20,
                color: !isEnabled
                    ? const Color(0xFFB8B0C6)
                    : (isSelected
                        ? AppColors.brandPurple
                        : AppColors.textMuted),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Shared Billing Line Row across Regular & Subscription Checkout.
class CheckoutPriceRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const CheckoutPriceRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared Grand Total Row matching Subscription Checkout typography & hierarchy.
class CheckoutGrandTotalRow extends StatelessWidget {
  final String label;
  final String value;

  const CheckoutGrandTotalRow({
    super.key,
    this.label = 'Grand Total',
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.brandPurple,
          ),
        ),
      ],
    );
  }
}

/// Shared Fixed Bottom Action Bar matching Subscription Checkout.
class CheckoutBottomActionBar extends StatelessWidget {
  final Widget child;
  final bool isDesktop;

  const CheckoutBottomActionBar({
    super.key,
    required this.child,
    this.isDesktop = false,
  });

  @override
  Widget build(BuildContext context) {
    final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
    final padBottom = MediaQuery.paddingOf(context).bottom;
    final safeBottom = viewBottom > padBottom ? viewBottom : padBottom;
    final bottomPad =
        isDesktop ? 16.0 : (safeBottom > 0 ? safeBottom + 10.0 : 14.0);

    return Container(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 40 : 16,
        12,
        isDesktop ? 40 : 16,
        bottomPad,
      ),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        border: const Border(top: BorderSide(color: Color(0xFFECE7F4))),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: child,
        ),
      ),
    );
  }
}
