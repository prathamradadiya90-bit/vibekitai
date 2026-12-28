# ReplyVibe AdMob test flow

Run these commands from the Flutter app directory. Debug and profile builds use
[Google’s sample app ID](https://developers.google.com/admob/flutter/quick-start)
and [official Android test units](https://developers.google.com/admob/android/test-ads).
The existing `AdaptiveBannerWidget` uses the fixed-size `AdSize.banner` unit.

## Automated checks

```sh
flutter analyze
flutter test test/home_ads_test.dart test/ads_service_test.dart test/result_and_api_client_test.dart
flutter test --platform chrome test/home_ads_test.dart
flutter build web --release
```

The Home tests use a zero-credit account and mocked API responses. They check the
order of the nonce, ad display and verification calls, match the reward ID and
nonce, and verify that duplicate callbacks, early dismissal and failed display
cannot grant extra credits. The native test also simulates a slow SDK startup
followed by no-fill. The browser test exercises the debug simulation.

## Android

1. Run `flutter devices`, then `flutter run -d <android-device-id>`. Use a free
   test account and finish or skip onboarding.
2. In Flutter logs, look for `[AdMob] SDK initialized` with
   `com.google.android.gms.ads.MobileAds: ready`. Check for `ad_load_success`
   events for rewarded, interstitial and banner ads. Initialization and ad
   availability are separate events.
3. Scroll to the bottom of Home. Check for **ADVERTISEMENT** and Google's
   **Test Ad** label. Pro accounts, pending loads and no-fill should occupy
   zero banner height. Leave Card Maker's existing interstitial trigger and
   frequency limits in place.
4. Use a free test account with zero credits and an unused daily ad slot.
   Enter a sample message and tap **Suggest replies**, then
   **Watch ad for +3 credits**. Dismiss early once and check that the balance
   is unchanged. Wait for the next rewarded load, retry and complete the ad.
5. Verify that `/v1/ads/request-nonce` precedes display and that only an earned
   callback starts `/v1/ads/verify-reward` with the same reward ID and nonce.
   The verifier can poll while waiting for server-side verification. A
   verified response should update the balance once. A daily-limit rejection
   must leave the balance unchanged.

Google's sample unit does not establish a production verification webhook for
this app. Use the mocked tests above for a deterministic +3 check. For a manual Android emulator test, set
`SKIP_SSV_VERIFY_FOR_DEV=true` in `backend/.dev.vars`, run
`npx wrangler d1 migrations apply vibekit-prod --local` and `npm run dev`
from `backend`, then run
`flutter run --dart-define=API_URL=http://10.0.2.2:8787` from `app`.
The development server credits the completed sample ad against the same
database used for generation. Production builds use the configured live
rewarded unit and its signed callback.

## Browser

Run `flutter run -d chrome` in debug mode, using a test backend with zero
credits, and repeat the Home reward steps. The console should show
`Simulating rewarded ad for local testing`. After 600 ms the existing
simulation fires the earned and close callbacks. It uses the same quota
handler as Android. Native banners and interstitials stay off in browsers.

The release build in `build/web/` does not simulate rewards. Tapping the ad
button there shows the mobile-only message and leaves credits unchanged.
