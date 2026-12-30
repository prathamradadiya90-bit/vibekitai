import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../storage/preferences_service.dart';
import '../../models/generation_models.dart';
import '../../models/quota_model.dart';
import '../../models/streak_model.dart';
import 'api_endpoints.dart';
import 'api_exception.dart';
import 'offline_fallback.dart';
import 'result.dart';

class ApiClient {
  final http.Client _client;
  final PreferencesService _prefs;
  final String _baseUrl;

  ApiClient({
    http.Client? client,
    required PreferencesService prefs,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _prefs = prefs,
        _baseUrl =
            (baseUrl ?? prefs.getCustomApiUrl() ?? AppConfig.defaultApiUrl)
                .replaceFirst(RegExp(r'/+$'), '');

  String get baseUrl => _baseUrl;

  void close() => _client.close();

  Map<String, String> _buildHeaders({String? idempotencyKey}) {
    final requestId = const Uuid().v4();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Request-Id': requestId,
      'X-App-Instance-Id': _prefs.getAppInstanceId(),
      'X-App-Version': AppConfig.appVersion,
      'X-Timezone-Offset': DateTime.now().timeZoneOffset.inMinutes.toString(),
    };
    final sessionToken = _prefs.getSessionToken();
    if (sessionToken != null && sessionToken.isNotEmpty) {
      headers['X-Session-Token'] = sessionToken;
    }
    if (idempotencyKey != null) {
      headers['X-Idempotency-Key'] = idempotencyKey;
      headers['Idempotency-Key'] = idempotencyKey;
    }
    return headers;
  }

  Future<Map<String, dynamic>> _executeWithRetry({
    required Future<http.Response> Function() action,
    required bool isIdempotent,
    int maxRetries = 2,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    int attempt = 0;
    while (true) {
      try {
        final response = await action().timeout(timeout);
        // Only retry transient 502/503/504 gateway errors for idempotent calls
        if (isIdempotent &&
            attempt < maxRetries &&
            (response.statusCode == 502 ||
                response.statusCode == 503 ||
                response.statusCode == 504)) {
          attempt++;
          await Future.delayed(Duration(milliseconds: 300 * (1 << attempt)));
          continue;
        }
        return _handleResponse(response);
      } on SocketException {
        if (isIdempotent && attempt < maxRetries) {
          attempt++;
          await Future.delayed(Duration(milliseconds: 300 * (1 << attempt)));
          continue;
        }
        throw const ApiException(
          code: 'NETWORK_UNAVAILABLE',
          message:
              'No internet connection. Please check your network and try again.',
          statusCode: 0,
        );
      } on http.ClientException {
        if (isIdempotent && attempt < maxRetries) {
          attempt++;
          await Future.delayed(Duration(milliseconds: 300 * (1 << attempt)));
          continue;
        }
        throw const ApiException(
          code: 'NETWORK_UNAVAILABLE',
          message:
              'Unable to reach server. Please check your connection and try again.',
          statusCode: 0,
        );
      } on TimeoutException {
        if (isIdempotent && attempt < maxRetries) {
          attempt++;
          await Future.delayed(Duration(milliseconds: 300 * (1 << attempt)));
          continue;
        }
        throw const ApiException(
          code: 'REQUEST_TIMEOUT',
          message: 'Request timed out. The server took too long to respond.',
          statusCode: 408,
        );
      } catch (e) {
        if (e is ApiException) rethrow;
        throw ApiException(
          code: 'UNKNOWN_ERROR',
          message: 'An unexpected connection error occurred: ${e.toString()}',
          statusCode: 0,
        );
      }
    }
  }

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body, {
    String? idempotencyKey,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final isIdempotent =
        idempotencyKey != null || endpoint.contains('/generations/');
    final finalIdempotencyKey =
        idempotencyKey ?? (isIdempotent ? const Uuid().v4() : null);
    final url = Uri.parse('$_baseUrl$endpoint');

    return _executeWithRetry(
      action: () => _client.post(
        url,
        headers: _buildHeaders(idempotencyKey: finalIdempotencyKey),
        body: jsonEncode(body),
      ),
      isIdempotent: isIdempotent,
      timeout: timeout,
    );
  }

  Future<Map<String, dynamic>> _get(
    String endpoint, {
    bool utc = false,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final url = Uri.parse('$_baseUrl$endpoint');

    return _executeWithRetry(
      action: () => _client.get(
        url,
        headers: _buildHeaders()..addAll(utc ? {'X-Timezone-Offset': '0'} : {}),
      ),
      isIdempotent: true, // GET is naturally idempotent
      timeout: timeout,
    );
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    Map<String, dynamic> data = {};
    try {
      if (response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      }
    } catch (_) {
      // In case body was not valid JSON
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final rawError = data['error'];
    final errorMap = rawError is Map<String, dynamic> ? rawError : null;
    final errorCode =
        (errorMap?['code'] as String?) ?? 'HTTP_${response.statusCode}';
    final errorMessage = (errorMap?['message'] as String?) ??
        'Request failed with status ${response.statusCode}';

    throw ApiException(
      code: errorCode,
      message: errorMessage,
      statusCode: response.statusCode,
      details: errorMap?['details'],
    );
  }

  // API Methods

  /// Fetches daily usage quota and subscription status
  Future<QuotaModel> getUsage({bool Function()? isCurrent}) async {
    try {
      final res = await _get(ApiEndpoints.usage);
      final quota = QuotaModel.fromJson(res);
      if (isCurrent == null || isCurrent()) {
        await _prefs.setCachedCredits(quota.totalCreditsRemaining);
        await _prefs.setCachedRewardedCredits(quota.rewardedCreditsRemaining);
        await _prefs.setCachedIsPro(quota.isPro);
        await _prefs.setCachedProCredits(quota.proCreditsRemaining);
        await _prefs
            .setCachedRewardedAdsWatchedToday(quota.rewardedAdsWatchedToday);
      }
      return quota;
    } catch (e) {
      debugPrint('ApiClient.getUsage error ($e). Returning cached quota.');
      final totalCached = _prefs.getCachedCredits();
      final rewardedCached =
          _prefs.getCachedRewardedCredits().clamp(0, totalCached);
      final freeCached = (totalCached - rewardedCached).clamp(0, 999);
      final isProCached = _prefs.getCachedIsPro();
      return QuotaModel(
        freeCreditsRemaining: freeCached,
        rewardedCreditsRemaining: rewardedCached,
        totalCreditsRemaining: totalCached,
        isPro: isProCached,
        proCreditsRemaining: isProCached ? _prefs.getCachedProCredits() : 0,
        proCycleResetsAt: null,
        rewardedAdsWatchedToday: _prefs.getCachedRewardedAdsWatchedToday(),
        maxRewardedAdsPerDay: AppConfig.maxDailyRewardedAds,
        resetAtUtc: '',
        isCachedFallback: true,
      );
    }
  }

  int _effectiveCachedCredits() {
    if (_prefs.getCachedIsPro() && _prefs.getCachedProCredits() > 0) {
      return _prefs.getCachedProCredits();
    }
    return _prefs.getCachedCredits();
  }

  bool _hasOfflineTemplates(Map<String, dynamic> body) => const {
        'English',
        'Hindi',
        'Hinglish',
        'Gujarati'
      }.contains(body['language']);

  Future<T> _runGenerationWithFallback<T>({
    required String endpoint,
    required Map<String, dynamic> body,
    required T Function(Map<String, dynamic> json) fromJson,
    required int Function(T result) getCreditsRemaining,
    required T Function(int newCredits) fallbackBuilder,
    required String logTag,
  }) async {
    try {
      // Generation endpoints allow up to 32s on the server (primary + fallback chain);
      // wait 40s so slow responses never abort into offline fallback while still charging a credit.
      final res = await _post(
        endpoint,
        body,
        timeout: const Duration(seconds: 40),
      );
      final parsed = fromJson(res);
      // Prefer authoritative split fields returned by the backend pipeline
      final hasExplicitPro = res['pro_credits_remaining'] is num;
      final hasExplicitTotal = res['total_credits_remaining'] is num;
      final hasExplicitFree = res['free_credits_remaining'] is num;
      final hasExplicitRewarded = res['rewarded_credits_remaining'] is num;
      final hasExplicitIsPro = res['is_pro'] is bool;
      if (hasExplicitIsPro) {
        await _prefs.setCachedIsPro(res['is_pro'] as bool);
      }
      if (hasExplicitRewarded) {
        await _prefs.setCachedRewardedCredits(
            (res['rewarded_credits_remaining'] as num).toInt().clamp(0, 9999));
      }
      if (hasExplicitPro && hasExplicitTotal) {
        await _prefs.setCachedProCredits(
            (res['pro_credits_remaining'] as num).toInt().clamp(0, 99999));
        await _prefs.setCachedCredits(
            (res['total_credits_remaining'] as num).toInt().clamp(0, 9999));
      } else if (hasExplicitFree && hasExplicitRewarded) {
        final total = (res['free_credits_remaining'] as num).toInt() +
            (res['rewarded_credits_remaining'] as num).toInt();
        await _prefs.setCachedCredits(total.clamp(0, 9999));
      } else {
        final remaining = getCreditsRemaining(parsed);
        if (_prefs.getCachedIsPro() && _prefs.getCachedProCredits() > 0) {
          await _prefs.setCachedProCredits(remaining);
        } else {
          await _prefs.setCachedCredits(remaining);
        }
      }
      return parsed;
    } on ApiException catch (e) {
      // Never mask quota, rate-limit, client validation, auth, ban, or safety errors with offline fallback
      final isClientOrPolicyError = e.statusCode == 400 ||
          e.statusCode == 401 ||
          e.statusCode == 403 ||
          e.statusCode == 404 ||
          e.statusCode == 409 ||
          e.statusCode == 422 ||
          e.statusCode == 429 ||
          e.code == 'QUOTA_EXCEEDED' ||
          e.code == 'RATE_LIMIT_EXCEEDED' ||
          e.code == 'IDEMPOTENCY_IN_PROGRESS' ||
          e.code == 'ACCOUNT_BANNED' ||
          e.code == 'VALIDATION_ERROR' ||
          e.message.toUpperCase().contains('SAFETY');
      if (isClientOrPolicyError || !_hasOfflineTemplates(body)) rethrow;
      debugPrint(
          'ApiClient.$logTag server/network error ($e). Using offline fallback without deducting credits.');
      return fallbackBuilder(_effectiveCachedCredits());
    } catch (e) {
      if (!_hasOfflineTemplates(body)) rethrow;
      debugPrint(
          'ApiClient.$logTag unexpected error ($e). Using offline fallback without deducting credits.');
      return fallbackBuilder(_effectiveCachedCredits());
    }
  }

  /// Generates 3 replies with selected tone and language
  Future<ReplyResponse> generateReply(ReplyRequest request) =>
      _runGenerationWithFallback<ReplyResponse>(
        endpoint: ApiEndpoints.generateReply,
        body: request.toJson(),
        fromJson: ReplyResponse.fromJson,
        getCreditsRemaining: (r) => r.creditsRemaining,
        fallbackBuilder: (c) => OfflineFallback.getFallbackReplies(request, c),
        logTag: 'generateReply',
      );

  /// Generates social captions, hooks, CTAs, and hashtags
  Future<CaptionResponse> generateCaption(CaptionRequest request) =>
      _runGenerationWithFallback<CaptionResponse>(
        endpoint: ApiEndpoints.generateCaption,
        body: request.toJson(),
        fromJson: CaptionResponse.fromJson,
        getCreditsRemaining: (r) => r.creditsRemaining,
        fallbackBuilder: (c) => OfflineFallback.getFallbackCaptions(request, c),
        logTag: 'generateCaption',
      );

  /// Generates profile bios and usernames
  Future<BioResponse> generateBio(BioRequest request) =>
      _runGenerationWithFallback<BioResponse>(
        endpoint: ApiEndpoints.generateBio,
        body: request.toJson(),
        fromJson: BioResponse.fromJson,
        getCreditsRemaining: (r) => r.creditsRemaining,
        fallbackBuilder: (c) => OfflineFallback.getFallbackBios(request, c),
        logTag: 'generateBio',
      );

  /// Analyzes text vibe, rates score, critiques, and suggests leveled-up rewrites
  Future<VibeCheckResponse> checkVibe(VibeCheckRequest request) =>
      _runGenerationWithFallback<VibeCheckResponse>(
        endpoint: ApiEndpoints.vibeCheck,
        body: request.toJson(),
        fromJson: VibeCheckResponse.fromJson,
        getCreditsRemaining: (r) => r.creditsRemaining,
        fallbackBuilder: (c) =>
            OfflineFallback.getFallbackVibeCheck(request, c),
        logTag: 'checkVibe',
      );

  /// Submits Play Store purchase token for server-side verification
  Future<Map<String, dynamic>> verifyPurchase({
    required String productId,
    required String purchaseToken,
    required String orderId,
  }) async {
    final res = await _post(ApiEndpoints.verifyPurchase, {
      'product_id': productId,
      'purchase_token': purchaseToken,
      'order_id': orderId,
    });
    if (res['is_verified'] == true) {
      await _prefs.setCachedIsPro(true);
    }
    return res;
  }

  /// Submits consumable credit pack token for server-side verification and crediting
  Future<Map<String, dynamic>> verifyCreditPack({
    required String productId,
    required String purchaseToken,
    required String orderId,
  }) async {
    final res = await _post(ApiEndpoints.verifyCreditPack, {
      'product_id': productId,
      'purchase_token': purchaseToken,
      'order_id': orderId,
    });
    if (res['credits_granted'] != null && (res['credits_granted'] as num) > 0) {
      final granted = (res['credits_granted'] as num).toInt();
      final current = _prefs.getCachedCredits();
      final currentRewarded = _prefs.getCachedRewardedCredits();
      await _prefs.setCachedCredits(current + granted);
      await _prefs.setCachedRewardedCredits(currentRewarded + granted);
    }
    return res;
  }

  /// Requests a fresh single-use nonce for AdMob SSV custom_data.
  /// Rethrows 429 daily-cap rejections so the UI never shows a wasted ad.
  Future<String?> requestAdNonce({String purpose = 'credits'}) async {
    try {
      final res = await _post(ApiEndpoints.requestAdNonce, {'purpose': purpose});
      return res['nonce'] as String?;
    } on ApiException catch (e) {
      if (e.statusCode == 429 || e.code == 'DAILY_REWARD_LIMIT_REACHED') {
        rethrow;
      }
      debugPrint('Error requesting ad nonce: $e');
      return null;
    } catch (e) {
      debugPrint('Error requesting ad nonce: $e');
      return null;
    }
  }

  /// Verifies an AdMob rewarded ad completion callback with SSV
  Future<Map<String, dynamic>> verifyRewardedAd({
    String? rewardId,
    String? transactionId,
    String? nonce,
    String? adNetwork,
  }) async {
    final res = await _post(ApiEndpoints.verifyReward, {
      if (rewardId != null) 'reward_id': rewardId,
      if (transactionId != null) 'transaction_id': transactionId,
      if (nonce != null) 'nonce': nonce,
      if (adNetwork != null) 'ad_network': adNetwork,
    });
    if (res['verified'] == true && res['credits_remaining'] != null) {
      await _prefs.setCachedCredits((res['credits_remaining'] as num).toInt());
      if (res['rewarded_credits_remaining'] is num) {
        await _prefs.setCachedRewardedCredits(
          (res['rewarded_credits_remaining'] as num).toInt(),
        );
      }
      if (res['rewarded_ads_watched_today'] is num) {
        await _prefs.setCachedRewardedAdsWatchedToday(
          (res['rewarded_ads_watched_today'] as num).toInt(),
        );
      }
    }
    return res;
  }

  /// Requests complete deletion of backend installation data
  Future<void> deleteUserData() async {
    await _post(ApiEndpoints.deleteData, {});
  }

  /// Sends user feedback message to backend
  Future<Map<String, dynamic>> sendFeedback(String message) async {
    return await _post(ApiEndpoints.feedback, {'message': message});
  }

  /// Fetches daily streak, XP level, and claimed milestones
  Future<StreakModel> getStreak() async {
    return StreakModel.fromJson(await _get(ApiEndpoints.streak, utc: true));
  }

  /// Records daily user activity checkin.
  Future<Map<String, dynamic>> checkinStreak(String action) {
    return _post(ApiEndpoints.streakCheckin, {
      'utc_offset_minutes': 0,
      'action': action,
    });
  }

  /// Claims milestone rewards for 3, 7, 14, or 30 days
  Future<Map<String, dynamic>> claimStreakMilestone(int milestoneDay) async {
    return await _post(ApiEndpoints.streakClaimMilestone, {
      'milestone_day': milestoneDay,
    });
  }

  /// Free users earn a streak freeze by watching a rewarded ad
  Future<Map<String, dynamic>> earnStreakFreeze() async {
    return await _post(ApiEndpoints.streakEarnFreeze, {});
  }

  /// Claims referral bonus (+2 credits)
  Future<Map<String, dynamic>> claimReferral(String referrerCode,
      {String? integrityToken}) async {
    final res = await _post(ApiEndpoints.claimReferral, {
      'referrer_code': referrerCode,
      if (integrityToken != null) 'integrity_token': integrityToken,
    });
    if (res['credits_awarded'] != null) {
      final awarded = (res['credits_awarded'] as num).toInt();
      if (awarded > 0) {
        final current = _prefs.getCachedCredits();
        final currentRewarded = _prefs.getCachedRewardedCredits();
        await _prefs.setCachedCredits(current + awarded);
        await _prefs.setCachedRewardedCredits(currentRewarded + awarded);
      }
    }
    return res;
  }

  /// Fetches referral code and statistics
  Future<Map<String, dynamic>> getReferralStats() async {
    final res = await _get(ApiEndpoints.referralStats);
    final code = res['referral_code'] as String?;
    if (code != null && code.trim().isNotEmpty) {
      await _prefs.setReferralCode(code);
    }
    return res;
  }

  /// Sends a privacy-safe discrete funnel analytics event to the backend.
  Future<void> logAnalyticsEvent(
    String eventName, {
    Map<String, dynamic>? parameters,
  }) async {
    final payload = <String, dynamic>{'event_name': eventName};
    if (parameters != null) {
      for (final entry in parameters.entries) {
        if (const {'action_type', 'plan_id', 'source', 'variant', 'error_code'}
            .contains(entry.key)) {
          payload[entry.key] = entry.value.toString();
        }
      }
    }
    await _post(
      ApiEndpoints.analytics,
      payload,
      timeout: const Duration(seconds: 6),
    );
  }

  /// Fetches remote configuration and feature flags
  Future<Map<String, dynamic>> getConfig() async {
    try {
      return await _get(ApiEndpoints.config);
    } catch (e) {
      return {};
    }
  }

  /// Functional Result wrapper for safe execution without throwing unhandled exceptions.
  Future<Result<T>> runCatching<T>(Future<T> Function() call) async {
    try {
      final res = await call();
      return Success(res);
    } on ApiException catch (e) {
      return Failure(e);
    } catch (e) {
      return Failure(ApiException(
        code: 'UNKNOWN_ERROR',
        message: e.toString(),
        statusCode: 0,
      ));
    }
  }

  Future<Result<QuotaModel>> getUsageSafe() => runCatching(getUsage);
  Future<Result<ReplyResponse>> generateReplySafe(ReplyRequest req) =>
      runCatching(() => generateReply(req));
  Future<Result<CaptionResponse>> generateCaptionSafe(CaptionRequest req) =>
      runCatching(() => generateCaption(req));
  Future<Result<BioResponse>> generateBioSafe(BioRequest req) =>
      runCatching(() => generateBio(req));
}
