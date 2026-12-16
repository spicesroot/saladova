import 'package:flutter/material.dart';
import '../tokens/app_colors.dart';

enum SaladovaNotificationTone { success, error, warning, info }

class SaladovaNotification {
  const SaladovaNotification._();

  static void show(
    BuildContext context, {
    required String message,
    SaladovaNotificationTone tone = SaladovaNotificationTone.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final (Color bg, Color border, Color fg, IconData icon) = switch (tone) {
      SaladovaNotificationTone.success => (
          const Color(0xFFECFDF5),
          const Color(0xFFA7F3D0),
          const Color(0xFF047857),
          Icons.check_circle_outline_rounded,
        ),
      SaladovaNotificationTone.error => (
          const Color(0xFFFEF2F2),
          const Color(0xFFFECACA),
          const Color(0xFFB91C1C),
          Icons.error_outline_rounded,
        ),
      SaladovaNotificationTone.warning => (
          const Color(0xFFFFFBEB),
          const Color(0xFFFDE68A),
          const Color(0xFFB45309),
          Icons.warning_amber_rounded,
        ),
      SaladovaNotificationTone.info => (
          const Color(0xFFF5F0FF),
          const Color(0xFFDDD6FE),
          AppColors.brandPurple,
          Icons.info_outline_rounded,
        ),
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          duration: duration,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          content: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 19, color: fg),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ),
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          messenger.hideCurrentSnackBar();
                          onAction();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: fg,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          actionLabel,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message: message,
        tone: SaladovaNotificationTone.success,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void showError(BuildContext context, String message) => show(
        context,
        message: message,
        tone: SaladovaNotificationTone.error,
      );

  static void showWarning(BuildContext context, String message) => show(
        context,
        message: message,
        tone: SaladovaNotificationTone.warning,
      );

  static void showInfo(BuildContext context, String message) => show(
        context,
        message: message,
        tone: SaladovaNotificationTone.info,
      );
}
