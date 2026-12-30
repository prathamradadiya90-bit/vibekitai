import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/api_exception.dart';
import '../providers/app_providers.dart';
import '../services/analytics_service.dart';
import '../../models/history_item.dart';
import '../../models/generation_models.dart';

/// Standard state representing an asynchronous AI generation cycle.
class GenerationState<TResult> {
  final bool isGenerating;
  final String? errorMessage;
  final bool isQuotaExceeded;
  final TResult? result;

  const GenerationState({
    this.isGenerating = false,
    this.errorMessage,
    this.isQuotaExceeded = false,
    this.result,
  });

  GenerationState<TResult> copyWith({
    bool? isGenerating,
    String? errorMessage,
    bool? isQuotaExceeded,
    TResult? result,
  }) {
    return GenerationState<TResult>(
      isGenerating: isGenerating ?? this.isGenerating,
      errorMessage: errorMessage,
      isQuotaExceeded: isQuotaExceeded ?? this.isQuotaExceeded,
      result: result ?? this.result,
    );
  }
}

/// Generic generation notifier that handles loading states, error mapping,
/// quota enforcement, credit synchronization, history storage, and analytics.
class GenerationNotifier<TRequest, TResult>
    extends StateNotifier<GenerationState<TResult>> {
  final Ref ref;

  GenerationNotifier(this.ref) : super(GenerationState<TResult>());

  Future<bool> execute({
    required TRequest request,
    required Future<TResult> Function() caller,
    required int Function(TResult result) getCreditsRemaining,
    required List<HistoryItem> Function(TResult result) buildHistoryItems,
    bool Function(TResult result)? isOfflineFallback,
    String actionType = 'general',
  }) async {
    // Guard against concurrent invocations / double-tap race conditions
    if (state.isGenerating) {
      return false;
    }

    // 1. Quota Check
    final quota = ref.read(quotaProvider);
    if (!quota.canGenerate) {
      state = state.copyWith(
        isGenerating: false,
        isQuotaExceeded: true,
        errorMessage: 'Daily credits exhausted. Upgrade to Pro or watch an ad.',
      );
      AnalyticsService.instance.logQuotaExceeded();
      return false;
    }

    // A retry must clear the previous error so the new result is visible.
    state = GenerationState<TResult>(isGenerating: true, result: state.result);

    try {
      // 2. Perform Network Call
      final result = await caller();
      if (!mounted) return false;

      // 3. Sync Credits from Authoritative Server Result (skip charge on local offline fallback)
      final offlineFallback = isOfflineFallback?.call(result) ?? false;
      if (!offlineFallback) {
        final remaining = getCreditsRemaining(result);
        if (result is GenerationQuotaSplit) {
          ref.read(quotaProvider.notifier).syncCredits(
                remaining,
                isPro: result.isPro,
                proCreditsRemaining: result.proCreditsRemaining,
                freeCreditsRemaining: result.freeCreditsRemaining,
                rewardedCreditsRemaining: result.rewardedCreditsRemaining,
                totalCreditsRemaining: result.totalCreditsRemaining,
              );
        } else {
          ref.read(quotaProvider.notifier).syncCredits(remaining);
        }
      }

      // 4. Record to Local History Database
      final historyItems = buildHistoryItems(result);
      if (historyItems.isNotEmpty) {
        final db = ref.read(localDatabaseProvider);
        await db.insertItems(historyItems);
        if (!mounted) return false;
        ref.read(historyRevisionProvider.notifier).state++;
      }

      // 5. Track Funnel Analytics
      AnalyticsService.instance.logGenerateSuccess(actionType);

      state = state.copyWith(
        isGenerating: false,
        result: result,
      );
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isGenerating: false,
        errorMessage: e.message,
        isQuotaExceeded: e.isQuotaExceeded,
      );
      if (e.isQuotaExceeded) {
        AnalyticsService.instance.logQuotaExceeded();
      }
      return false;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isGenerating: false,
        errorMessage: 'An error occurred: $e',
      );
      return false;
    }
  }

  void reset() {
    state = GenerationState<TResult>();
  }
}
