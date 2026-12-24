# VibeKit AI — Flutter Mobile Client ⚡

VibeKit AI is a production-grade Android application built with **Flutter (Material 3, Riverpod 2.x, GoRouter)**. It provides context-aware replies, viral social captions, and a 100% offline local-first quote & meme card designer.

---

## 📱 Features

- **Reply Studio:** Context-aware reply generator across 8 tones (*Funny, Friendly, Flirty, Confident, Professional, Polite, Supportive, Witty*) and 4 languages (*English, Hindi, Hinglish, Gujarati*).
- **Caption Lab:** Reel hooks, viral captions, CTAs, and hashtags for Instagram Reels, Posts, WhatsApp Status, and YouTube Shorts.
- **Meme & Card Maker:** 100% offline local card engine using Flutter's native `RepaintBoundary` (pixel ratio 3.0), 8 built-in designer templates, 3 aspect ratios (1:1, 9:16, 4:5), and watermark controls.
- **Daily Creative Challenge:** Bundled offline creative prompts.
- **History & Favorites:** SQLite storage with search, category filtering, one-tap copy/share, and data deletion.
- **Monetisation:** Integrated Google AdMob (banner + verified rewarded ads) and Google Play In-App Billing (`vibekit_pro_monthly`, `vibekit_pro_yearly`).

---

## Quick Chat Bubble on Android

1. In Settings, turn on **Quick Chat Bubble**, allow ReplyVibe AI to display over other apps and return to ReplyVibe.
2. Copy a message in a chat, then tap the floating icon. Review or edit the text, choose a tone and tap **Generate replies**. Tap Copy to return to the chat and paste. Drag the button to reposition it.
3. Disable the bubble in Settings or tap **Stop bubble** in the foreground notification. Enable it again after a reboot or if Android stops the service.

Without overlay access, select text and choose **Reply with ReplyVibe** in apps that expose Android text actions. An editable selection also allows replacing that selection. **Share → ReplyVibe AI** opens the full studio. The optional ReplyVibe keyboard shortcut opens the same compact panel without changing another keyboard’s toolbar.

The native overlay uses the bottom edge of the space Android makes available above the keyboard. It docks near the screen edge when no keyboard inset is supplied. Some apps and protected system screens suppress overlays. The service has no Accessibility integration, clipboard listener, screen capture or polling loop. Only the focused panel reads copied text on open. Marked sensitive clips are skipped. Quick replies use the existing reply API and credits and do not create local History entries.

Before publishing, complete the [Google Play foreground service declaration](https://support.google.com/googleplay/android-developer/answer/13392821) for the [specialUse service](https://developer.android.com/develop/background-work/services/fgs/service-types#special-use). Explain why the visible shortcut needs to stay available across apps and what users lose if interrupted. Include a video of enabling, using and stopping the bubble, and review the Data safety disclosure. Play approval is subject to review.

## 🛠️ Technology Stack & Dependencies

- **Framework:** Flutter SDK `3.24+` / `3.47+` (Dart 3.x)
- **State Management:** `flutter_riverpod: ^2.6.1`
- **Navigation:** `go_router: ^14.8.0`
- **Local Storage:** `sqflite: ^2.4.1`, `shared_preferences: ^2.3.5`
- **Monetisation:** `google_mobile_ads: ^9.1.0`, `in_app_purchase: ^3.2.0`
- **Native Sharing:** `share_plus: ^10.1.4`, `url_launcher: ^6.3.1`
- The app bundles six [Google Fonts](https://github.com/google/fonts/tree/main/ofl) families for offline use. Their licenses are in `assets/fonts/licenses.txt`.

---

## 🚀 Running & Testing

```bash
# Install dependencies
flutter pub get

# Run static analysis (0 errors, 0 warnings)
flutter analyze

# Run unit and widget tests
flutter test

# Run locally on connected device or emulator
flutter run

# Run with custom backend API URL
flutter run --dart-define=API_URL=https://api.vibekit.ai
```

---

## 📦 Building Release Bundle

Use the existing Play upload keystore and Android AdMob app ID in `android/key.properties` (see `android/key.properties.example`).

```bash
# Generate signed Android App Bundle (AAB) for Google Play Console
version=$(awk '/^version:/ {print $2}' pubspec.yaml)
flutter build appbundle --release --split-debug-info="build/symbols/$version"
```

Archive the versioned `build/symbols/` directory and `build/app/outputs/mapping/release/mapping.txt` before cleaning or rebuilding. To decode a Flutter trace, run `flutter symbolize -i trace.txt -d <matching-ABI.symbols>`.

The output file is generated at `build/app/outputs/bundle/release/app-release.aab`.

Before uploading, check that Android startup can still instantiate WorkManager’s database after shrinking. Run this on macOS or Linux with Android SDK build tools installed.

```bash
./tool/check_android_release.sh build/app/outputs/bundle/release/app-release.aab
```
