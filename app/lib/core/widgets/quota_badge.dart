import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../constants/app_colors.dart';
import '../providers/app_providers.dart';
import 'dribbble_widgets.dart';

/// Capsule black pill badge showing remaining credits or Pro active status.
class QuotaBadge extends ConsumerWidget {
  const QuotaBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPro = ref.watch(quotaProvider.select((q) => q.isPro));
    final proCredits =
        ref.watch(quotaProvider.select((q) => q.proCreditsRemaining));
    final rewardedCredits =
        ref.watch(quotaProvider.select((q) => q.rewardedCreditsRemaining));
    final totalCredits =
        ref.watch(quotaProvider.select((q) => q.totalCreditsRemaining));

    if (isPro) {
      final label = rewardedCredits > 0
          ? (proCredits > 0
              ? 'Pro · $proCredits (+$rewardedCredits)'
              : 'Pro · $rewardedCredits bonus')
          : 'Pro · $proCredits credits';
      return InkWell(
        onTap: () => context.push('/paywall'),
        borderRadius: BorderRadius.circular(999),
        child: BlackStatPill(label: label),
      );
    }

    final hasCredits = totalCredits > 0;
    return InkWell(
      onTap: () => context.push('/paywall'),
      borderRadius: BorderRadius.circular(999),
      child: BlackStatPill(
        label: totalCredits == 1 ? '1 credit' : '$totalCredits credits',
        color: hasCredits ? context.activeInk : AppColors.error,
        textColor: hasCredits ? context.activeOnInk : Colors.white,
      ),
    );
  }
}
