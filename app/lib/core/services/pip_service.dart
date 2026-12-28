import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Manages opt-in Android Picture-in-Picture (PiP) mini window state.
/// Keeps only the latest generated preview text in memory so users can pin
/// ReplyVibe AI beside messaging apps and copy replies with one tap.
class PipService extends ChangeNotifier {
  static const MethodChannel defaultChannel =
      MethodChannel('com.vibekit.vibekit_ai/pip');

  final MethodChannel _channel;
  final bool _platformEligible;

  bool _initialized = false;
  bool _isSupported = false;
  bool _isInPipMode = false;
  String _previewLabel = 'Ready to reply';
  String _previewText = '';

  PipService({
    MethodChannel? channel,
    bool? platformEligible,
  })  : _channel = channel ?? defaultChannel,
        _platformEligible = platformEligible ??
            (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  bool get isSupported => _isSupported;
  bool get isInPipMode => _isInPipMode;
  String get previewLabel => _previewLabel;
  String get previewText => _previewText;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    if (!_platformEligible) return;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onPipModeChanged') {
        final active = call.arguments == true;
        if (_isInPipMode != active) {
          _isInPipMode = active;
          notifyListeners();
        }
      }
    });

    try {
      final supported = await _channel.invokeMethod<bool>('isSupported');
      _isSupported = supported == true;
      notifyListeners();
    } on MissingPluginException {
      _isSupported = false;
    } on PlatformException {
      _isSupported = false;
    }
  }

  /// Updates the in-memory preview text shown inside the PiP mini window and
  /// wired to the native Android PiP "Copy" RemoteAction button.
  Future<void> updateContent({
    required String text,
    String label = 'Latest reply',
  }) async {
    final trimmed = text.trim();
    final bounded = trimmed.length > 2000 ? trimmed.substring(0, 2000) : trimmed;
    final cleanLabel = label.trim().isEmpty ? 'Latest reply' : label.trim();

    if (_previewText != bounded || _previewLabel != cleanLabel) {
      _previewText = bounded;
      _previewLabel = cleanLabel;
      notifyListeners();
    }

    if (!_platformEligible || !_isSupported) return;
    try {
      await _channel.invokeMethod<void>('updatePipContent', {
        'text': bounded,
        'label': cleanLabel,
      });
    } on MissingPluginException {
      // Ignore safely in tests / unsupported hosts
    } on PlatformException {
      // Ignore transient OEM PiP update failures
    }
  }

  /// Enters Android Picture-in-Picture mini window mode when supported.
  /// Returns true if Android transitioned into PiP mode.
  Future<bool> enterPip({String? text, String? label}) async {
    if (!_platformEligible) return false;
    if (!_initialized) await init();
    if (!_isSupported) return false;

    if (text != null) {
      final trimmed = text.trim();
      _previewText =
          trimmed.length > 2000 ? trimmed.substring(0, 2000) : trimmed;
    }
    if (label != null && label.trim().isNotEmpty) {
      _previewLabel = label.trim();
    }
    notifyListeners();

    try {
      final entered = await _channel.invokeMethod<bool>('enterPip', {
        'text': _previewText,
        'label': _previewLabel,
      });
      return entered == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  void dispose() {
    if (_platformEligible) {
      _channel.setMethodCallHandler(null);
    }
    super.dispose();
  }
}

final pipServiceProvider = ChangeNotifierProvider<PipService>((ref) {
  return PipService();
});
