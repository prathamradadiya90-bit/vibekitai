import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_durations.dart';
import '../constants/app_spacing.dart';
import 'motion_widgets.dart';

/// Signature full-pill primary button matching the Dribbble rounded aesthetic.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.width,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      enabled: onPressed != null && !isLoading,
      child: SizedBox(
        width: width ?? double.infinity,
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: context.activeInk,
            foregroundColor: context.activeOnInk,
            minimumSize: const Size(0, 52),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            shape: const StadiumBorder(),
          ),
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppDurations.fast,
            child: isLoading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.activeOnInk,
                    ),
                  )
                : Row(
                    key: ValueKey('label_$label'),
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(label, textAlign: TextAlign.center)),
                      if (icon != null) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Icon(icon, size: 17),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
