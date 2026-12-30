import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/analytics_service.dart';
import '../../../models/streak_model.dart';

class GenerationStreakReward {
  const GenerationStreakReward(this.days, this.xp);

  final int days;
  final int xp;
}

final generationStreakRewardProvider =
    StateProvider<GenerationStreakReward?>((ref) => null);

class StreakNotifier extends StateNotifier<StreakModel> {
  final ApiClient _client;
  final Ref? _ref;
  String? _lastError;
  Future<void> _pendingCheckin = Future.value();
  Timer? _midnightTimer;
  int _resetVersion = 0;

  String? get lastError => _lastError;

  StreakNotifier(this._client, [this._ref]) : super(StreakModel.initial()) {
    fetchStreak();
  }

  int _readBonusXp() {
    try {
      return _ref?.read(preferencesServiceProvider).getAchievementBonusXp() ??
          0;
    } catch (_) {
      return 0;
    }
  }

  Future<T> _afterPendingCheckin<T>(Future<T> Function() operation) {
    final next = _pendingCheckin.then((_) => operation());
    _pendingCheckin = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> fetchStreak() => _afterPendingCheckin(() async {
        if (!mounted) return;
        final version = _resetVersion;
        _updateActivity(state);
        try {
          final streak = await _client.getStreak();
          if (!mounted || version != _resetVersion) return;
          final totalXp = streak.totalXp + _readBonusXp();
          _updateActivity(streak.copyWith(
            totalXp: totalXp,
            level: totalXp ~/ 100 + 1,
          ));
        } catch (_) {
          // Keep the last known streak when offline.
        }
      });

  void _syncSmartReminder(StreakModel streak) {
    final ref = _ref;
    if (ref == null) return;
    try {
      if (!ref.read(preferencesServiceProvider).getNotificationsEnabled()) {
        return;
      }
      final notifications = ref.read(notificationServiceProvider);
      if (!notifications.isInitialized) return;
      const milestones = [(3, 1), (7, 1), (30, 2)];
      int? daysLeft;
      int? bonusCredits;
      for (final (day, credits) in milestones) {
        if (!streak.claimedMilestones.contains(day) &&
            day > streak.currentStreak) {
          daysLeft = day - streak.currentStreak;
          bonusCredits = credits;
          break;
        }
      }
      unawaited(
        notifications.scheduleSmartDailyReminder(
          currentStreak: streak.currentStreak,
          checkedInToday: streak.checkedInToday,
          nextMilestoneDaysLeft: daysLeft,
          nextMilestoneCredits: bonusCredits,
        ),
      );
    } catch (_) {
      // Non-fatal in headless tests or before notification init
    }
  }

  void _updateActivity(StreakModel streak) {
    final now = DateTime.now().toUtc();
    state = streak.atUtcDate(now);
    _syncSmartReminder(state);
    _midnightTimer?.cancel();
    if (state.currentStreak > 0) {
      final midnight = DateTime.utc(now.year, now.month, now.day + 1);
      _midnightTimer = Timer(midnight.difference(now), () => fetchStreak());
    }
  }

  void updateStreakLocally(StreakModel updated) {
    if (!mounted) return;
    _updateActivity(updated);
  }

  void reset() {
    if (!mounted) return;
    _resetVersion++;
    _updateActivity(StreakModel.initial());
  }

  Future<int> recordAction(String action) {
    final version = _resetVersion;
    return _afterPendingCheckin(() async {
      if (!mounted || version != _resetVersion) return -1;
      var xpAwarded = -1;
      try {
        final res = await _client.checkinStreak(action);
        if (!mounted || version != _resetVersion) return -1;
        if (res['success'] == true) {
          xpAwarded = (res['xp_awarded'] as num?)?.toInt() ?? 0;
          final prevStreak = state.currentStreak;
          final nextStreak =
              (res['current_streak'] as num?)?.toInt() ?? prevStreak;
          final newXp = state.totalXp + xpAwarded;
          final freezeUsed = res['streak_preserved_by_freeze'] == true;
          _updateActivity(state.copyWith(
            currentStreak: nextStreak,
            longestStreak: (res['longest_streak'] as num?)?.toInt(),
            lastCheckinDate: res['last_checkin_date'] as String? ??
                (action == 'generate'
                    ? DateTime.now().toUtc().toIso8601String().split('T').first
                    : state.lastCheckinDate),
            freezeCount: (res['freeze_count'] as num?)?.toInt() ??
                (freezeUsed && state.freezeCount > 0
                    ? state.freezeCount - 1
                    : state.freezeCount),
            totalXp: newXp,
            level: newXp ~/ 100 + 1,
          ));
          if (nextStreak > prevStreak) {
            AnalyticsService.instance.logStreakDay(nextStreak);
          }
        }
      } catch (_) {
        // The answer is still available if the streak request fails.
      }
      if (mounted && version == _resetVersion && action == 'generate') {
        _ref?.read(generationStreakRewardProvider.notifier).state =
            GenerationStreakReward(state.currentStreak, xpAwarded);
      }
      return xpAwarded;
    });
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    super.dispose();
  }

  Future<bool> claimMilestone(int day, [WidgetRef? fallbackRef]) async {
    try {
      final res = await _client.claimStreakMilestone(day);
      if (!mounted) return false;
      if (res['success'] == true) {
        final updated = List<int>.from(state.claimedMilestones);
        if (!updated.contains(day)) updated.add(day);
        state = state.copyWith(claimedMilestones: updated);
        if (_ref != null) {
          _ref.read(quotaProvider.notifier).refresh();
        } else if (fallbackRef != null) {
          fallbackRef.read(quotaProvider.notifier).refresh();
        }
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> earnFreeze({bool retryForSsv = false}) async {
    _lastError = null;
    final maxAttempts = retryForSsv ? 4 : 1;
    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      if (attempt > 0) {
        await Future.delayed(Duration(milliseconds: 1000 * attempt));
      }
      if (!mounted) return false;
      try {
        final res = await _client.earnStreakFreeze();
        if (!mounted) return false;
        if (res['success'] == true) {
          state = state.copyWith(
            freezeCount: (res['freeze_count'] as num?)?.toInt() ??
                (state.freezeCount + 1),
          );
          _ref?.read(quotaProvider.notifier).refresh();
          return true;
        }
        _lastError = 'Could not unlock a streak freeze right now.';
        return false;
      } on ApiException catch (e) {
        if (retryForSsv &&
            e.code == 'AD_REQUIRED' &&
            attempt < maxAttempts - 1) {
          continue;
        }
        _lastError = e.message;
        return false;
      } catch (_) {
        _lastError =
            'Network error. Please check your connection and try again.';
        return false;
      }
    }
    return false;
  }
}

final streakProvider =
    StateNotifierProvider<StreakNotifier, StreakModel>((ref) {
  final client = ref.watch(apiClientProvider);
  return StreakNotifier(client, ref);
});
