import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/network/api_client.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'HIGH-05: clearAllKeepingInstanceIdForPendingDelete preserves app_instance_id and marks retry flag',
      () async {
    SharedPreferences.setMockInitialValues({
      'app_instance_id': 'inst-keep-123',
      'cached_credits': 9,
      'cached_rewarded_credits': 6,
      'cached_is_pro': true,
      'onboarding_done': true,
      'selected_language': 'Hindi',
    });
    final prefs = await PreferencesService.create();

    await prefs.clearAllKeepingInstanceIdForPendingDelete();

    expect(prefs.getAppInstanceId(), 'inst-keep-123');
    expect(prefs.hasPendingServerDelete(), isTrue);
    expect(prefs.getCachedIsPro(), isFalse);
    expect(prefs.isOnboardingCompleted(), isFalse);
    expect(prefs.getLanguage(), 'English');
    expect(prefs.getCachedRewardedCredits(), 0);
  });

  test(
      'CRIT-03: verifyCreditPack surfaces 400/402 errors without silently succeeding',
      () async {
    SharedPreferences.setMockInitialValues({'app_instance_id': 'u-pack-1'});
    final prefs = await PreferencesService.create();
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {'code': 'NOT_PURCHASED', 'message': 'Pending payment'},
          }),
          402,
        );
      }),
    );
    addTearDown(client.close);

    expect(
      () => client.verifyCreditPack(
        productId: 'vibekit_credits_50',
        purchaseToken: 'tok_pending',
        orderId: 'ord_pending',
      ),
      throwsA(isA<Exception>()),
    );
  });
}
