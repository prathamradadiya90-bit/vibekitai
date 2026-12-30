import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class PreferencesService {
  static const String _keyAppInstanceId = 'app_instance_id';
  static const String _keyPendingServerDelete = 'pending_server_delete_v1';
  static const String _keyOnboardingDone = 'onboarding_done';
  static const String _keyThemeMode = 'theme_mode';
  static const String _keyLanguage = 'selected_language';
  static const String _keyCredits = 'cached_credits';
  static const String _keyIsPro = 'cached_is_pro';
  static const String _keySuccessGenerations = 'successful_generations_count';
  static const String _keyReviewPrompted = 'review_prompted_done';
  static const String _keySessionToken = 'auth_session_token';
  static const String _keyCustomApiUrl = 'custom_api_url';

  final SharedPreferences _prefs;

  PreferencesService(this._prefs);

  // An older installation can have a different type under an existing key.
  // Ignore only that value, leaving other settings and saved work intact.
  T? _read<T>(String key) {
    final value = _prefs.get(key);
    return value is T ? value : null;
  }

  List<String>? _strings(String key) =>
      _read<List<Object?>>(key)?.whereType<String>().toList();

  static Future<PreferencesService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  String? getCustomApiUrl() {
    // Release builds always talk to the pinned production backend URL.
    if (kReleaseMode) return null;
    final url = _read<String>(_keyCustomApiUrl)?.trim();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  Future<void> setCustomApiUrl(String? url) async {
    if (kReleaseMode) return;
    if (url == null || url.trim().isEmpty) {
      await _prefs.remove(_keyCustomApiUrl);
    } else {
      await _prefs.setString(_keyCustomApiUrl, url.trim());
    }
  }

  bool hasPendingServerDelete() => _read<bool>(_keyPendingServerDelete) ?? false;

  Future<void> setPendingServerDelete(bool value) async {
    if (value) {
      await _prefs.setBool(_keyPendingServerDelete, true);
    } else {
      await _prefs.remove(_keyPendingServerDelete);
    }
  }

  /// Clears all local user data while keeping the installation ID and a retry
  /// marker so an offline GDPR delete request can finish once back online.
  Future<void> clearAllKeepingInstanceIdForPendingDelete() async {
    final existingId = _read<String>(_keyAppInstanceId);
    await _prefs.clear();
    if (existingId != null && existingId.isNotEmpty) {
      await _prefs.setString(_keyAppInstanceId, existingId);
      await _prefs.setBool(_keyPendingServerDelete, true);
    }
  }

  /// Cryptographic pseudonymous installation ID used for daily quota anchoring.
  /// Never ties to personal information.
  String getAppInstanceId() {
    String? id = _read<String>(_keyAppInstanceId);
    if (id == null || id.isEmpty) {
      id = const Uuid().v4();
      _prefs.setString(_keyAppInstanceId, id);
    }
    return id;
  }

  bool isOnboardingCompleted() {
    return _read<bool>(_keyOnboardingDone) ?? false;
  }

  Future<void> setOnboardingCompleted(bool value) async {
    await _prefs.setBool(_keyOnboardingDone, value);
  }

  String getThemeMode() {
    return _read<String>(_keyThemeMode) ?? 'light';
  }

  Future<void> setThemeMode(String mode) async {
    await _prefs.setString(_keyThemeMode, mode);
  }

  String getLanguage() {
    return _read<String>(_keyLanguage) ?? 'English';
  }

  Future<void> setLanguage(String lang) async {
    await _prefs.setString(_keyLanguage, lang);
  }

  static const String _keyLastCreditResetDate = 'last_credit_reset_date';
  static const String _keyRewardedAdsWatched = 'rewarded_ads_watched_today';
  static const String _keyRewardedCredits = 'cached_rewarded_credits';
  static const String _keyProCredits = 'cached_pro_credits';
  static const String _keyAchievementBonusXp = 'achievement_bonus_xp';
  static const String _keyWebHistoryJson = 'web_history_items_json';
  static const String _keyNotificationsEnabled = 'streak_notifications_enabled';
  static const String _keyReferralCode = 'public_referral_code';
  static const String _keySavedPresets = 'studio_context_presets_v1';
  static const String _keyVoiceProfile = 'user_voice_profile_v1';
  static const String _keyAuraArchetype = 'aura_archetype_v1';
  static const String _keyUnlockedTemplatesPrefix = 'temp_unlocked_tpl_';

  /// Returns the current UTC calendar date (YYYY-MM-DD) used to align daily resets with the server.
  String getTodayUtcDateStr() {
    final now = DateTime.now().toUtc();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Backward-compatible alias that now returns the canonical UTC calendar date.
  String getTodayLocalDateStr() => getTodayUtcDateStr();

  String? getLastCreditResetDate() {
    return _read<String>(_keyLastCreditResetDate);
  }

  Future<void> setLastCreditResetDate(String dateStr) async {
    await _prefs.setString(_keyLastCreditResetDate, dateStr);
  }

  int getCachedRewardedCredits() {
    return (_read<int>(_keyRewardedCredits) ?? 0).clamp(0, 9999);
  }

  Future<void> setCachedRewardedCredits(int credits) async {
    await _prefs.setInt(_keyRewardedCredits, credits.clamp(0, 9999));
  }

  int getCachedProCredits() {
    return (_read<int>(_keyProCredits) ?? 0).clamp(0, 99999);
  }

  Future<void> setCachedProCredits(int credits) async {
    await _prefs.setInt(_keyProCredits, credits.clamp(0, 99999));
  }

  int getCachedRewardedAdsWatchedToday() {
    checkAndPerformDailyLocalReset();
    return (_read<int>(_keyRewardedAdsWatched) ?? 0).clamp(0, 100);
  }

  Future<void> setCachedRewardedAdsWatchedToday(int count) async {
    await _prefs.setInt(_keyRewardedAdsWatched, count.clamp(0, 100));
  }

  int getAchievementBonusXp() {
    return (_read<int>(_keyAchievementBonusXp) ?? 0).clamp(0, 1000000);
  }

  Future<int> addAchievementBonusXp(int delta) async {
    final updated = (getAchievementBonusXp() + delta).clamp(0, 1000000);
    await _prefs.setInt(_keyAchievementBonusXp, updated);
    return updated;
  }

  bool getNotificationsEnabled() {
    return _read<bool>(_keyNotificationsEnabled) ?? true;
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _prefs.setBool(_keyNotificationsEnabled, enabled);
  }

  String? getReferralCode() {
    final code = _read<String>(_keyReferralCode)?.trim();
    return (code != null && code.isNotEmpty) ? code : null;
  }

  Future<void> setReferralCode(String? code) async {
    if (code == null || code.trim().isEmpty) {
      await _prefs.remove(_keyReferralCode);
    } else {
      await _prefs.setString(_keyReferralCode, code.trim());
    }
  }

  List<String> getSavedPresets() {
    return _strings(_keySavedPresets) ?? [];
  }

  Future<void> setSavedPresets(List<String> presets) async {
    await _prefs.setStringList(_keySavedPresets, presets.take(8).toList());
  }

  String? getVoiceProfileJson() {
    return _read<String>(_keyVoiceProfile);
  }

  Future<void> setVoiceProfileJson(String rawJson) async {
    await _prefs.setString(_keyVoiceProfile, rawJson);
  }

  String? getAuraArchetype() {
    final val = _read<String>(_keyAuraArchetype)?.trim();
    return (val != null && val.isNotEmpty) ? val : null;
  }

  Future<void> setAuraArchetype(String? archetype) async {
    if (archetype == null || archetype.trim().isEmpty) {
      await _prefs.remove(_keyAuraArchetype);
    } else {
      await _prefs.setString(_keyAuraArchetype, archetype.trim());
    }
  }

  /// Checks whether a Pro card template has an active 24h rewarded-ad unlock.
  bool isTemplateTempUnlocked(String templateId) {
    final expiryMs = _read<int>('$_keyUnlockedTemplatesPrefix$templateId');
    if (expiryMs == null) return false;
    return DateTime.now().millisecondsSinceEpoch < expiryMs;
  }

  /// Grants a temporary unlock (default 24 hours) for a Pro card template.
  Future<void> grantTemplateTempUnlock(
    String templateId, {
    Duration duration = const Duration(hours: 24),
  }) async {
    final expiryMs = DateTime.now().add(duration).millisecondsSinceEpoch;
    await _prefs.setInt('$_keyUnlockedTemplatesPrefix$templateId', expiryMs);
  }

  String? getWebHistoryJson() {
    return _read<String>(_keyWebHistoryJson);
  }

  Future<void> setWebHistoryJson(String? json) async {
    if (json == null || json.isEmpty) {
      await _prefs.remove(_keyWebHistoryJson);
    } else {
      await _prefs.setString(_keyWebHistoryJson, json);
    }
  }

  /// Automatically verifies if a new calendar day has started.
  /// If today is a new day, resets daily free credits while preserving carried-over rewarded credits.
  bool checkAndPerformDailyLocalReset({int defaultDailyCredits = 3}) {
    final today = getTodayLocalDateStr();
    final lastReset = getLastCreditResetDate();
    if (lastReset == null) {
      _prefs.setString(_keyLastCreditResetDate, today);
      return false;
    }
    if (lastReset != today) {
      final preservedRewarded = getCachedRewardedCredits();
      _prefs.setString(_keyLastCreditResetDate, today);
      _prefs.setInt(_keyCredits, defaultDailyCredits + preservedRewarded);
      _prefs.setInt(_keyRewardedAdsWatched, 0);
      return true;
    }
    return false;
  }

  int getCachedCredits() {
    checkAndPerformDailyLocalReset();
    return (_read<int>(_keyCredits) ?? 3).clamp(0, 9999);
  }

  Future<void> setCachedCredits(int credits) async {
    await _prefs.setInt(_keyCredits, credits.clamp(0, 9999));
  }

  bool getCachedIsPro() {
    return _read<bool>(_keyIsPro) ?? false;
  }

  Future<void> setCachedIsPro(bool isPro) async {
    await _prefs.setBool(_keyIsPro, isPro);
  }

  int getSuccessfulGenerationsCount() {
    return _read<int>(_keySuccessGenerations) ?? 0;
  }

  Future<int> incrementSuccessfulGenerations() async {
    final count = getSuccessfulGenerationsCount() + 1;
    await _prefs.setInt(_keySuccessGenerations, count);
    return count;
  }

  bool hasPromptedReview() {
    return _read<bool>(_keyReviewPrompted) ?? false;
  }

  Future<void> setPromptedReview(bool value) async {
    await _prefs.setBool(_keyReviewPrompted, value);
  }

  String? getSessionToken() {
    return _read<String>(_keySessionToken);
  }

  Future<void> setSessionToken(String? token) async {
    if (token == null) {
      await _prefs.remove(_keySessionToken);
    } else {
      await _prefs.setString(_keySessionToken, token);
    }
  }

  // --- Achievement & Progress Tracking ---
  static const String _keyUnlockedAchievements = 'unlocked_achievements_list';
  static const String _keyTonesUsed = 'tones_used_set';
  static const String _keyLanguagesUsed = 'languages_used_set';
  static const String _keyCardsExported = 'cards_exported_count';
  static const String _keyChallengesSolved = 'challenges_solved_count';

  List<String> getUnlockedAchievements() {
    return _strings(_keyUnlockedAchievements) ?? [];
  }

  Future<void> saveUnlockedAchievement(String id) async {
    final list = getUnlockedAchievements();
    if (!list.contains(id)) {
      list.add(id);
      await _prefs.setStringList(_keyUnlockedAchievements, list);
    }
  }

  List<String> getTonesUsed() {
    return _strings(_keyTonesUsed) ?? [];
  }

  Future<void> recordToneUsed(String tone) async {
    final list = getTonesUsed();
    if (!list.contains(tone)) {
      list.add(tone);
      await _prefs.setStringList(_keyTonesUsed, list);
    }
  }

  List<String> getLanguagesUsed() {
    return _strings(_keyLanguagesUsed) ?? [];
  }

  Future<void> recordLanguageUsed(String lang) async {
    final list = getLanguagesUsed();
    if (!list.contains(lang)) {
      list.add(lang);
      await _prefs.setStringList(_keyLanguagesUsed, list);
    }
  }

  int getCardsExportedCount() {
    return _read<int>(_keyCardsExported) ?? 0;
  }

  Future<int> incrementCardsExported() async {
    final count = getCardsExportedCount() + 1;
    await _prefs.setInt(_keyCardsExported, count);
    return count;
  }

  int getChallengesSolvedCount() {
    return _read<int>(_keyChallengesSolved) ?? 0;
  }

  Future<int> incrementChallengesSolved() async {
    final count = getChallengesSolvedCount() + 1;
    await _prefs.setInt(_keyChallengesSolved, count);
    return count;
  }

  Future<void> clearAll() async {
    await _prefs.clear();
  }
}
