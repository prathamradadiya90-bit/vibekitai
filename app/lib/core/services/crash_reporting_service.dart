import 'package:flutter/foundation.dart';

/// Local Flutter error diagnostics. No network reporter or native crash handler.
class CrashReportingService {
  CrashReportingService._();
  static final CrashReportingService instance = CrashReportingService._();

  static final RegExp _emailRegex =
      RegExp(r'[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+');
  static final RegExp _phoneRegex =
      RegExp(r'\b(?:\+?\d{1,3}[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}\b');
  static final RegExp _ipRegex = RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}\b');

  final List<String> _breadcrumbs = [];
  static const int _maxBreadcrumbs = 50;

  /// Initializes global error handlers for Flutter and PlatformDispatcher.
  void initialize() {
    FlutterError.onError = (FlutterErrorDetails details) {
      recordFlutterError(details);
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      recordError(error, stack, fatal: true);
      return true;
    };

    addBreadcrumb('App initialized');
  }

  /// Records and sanitizes a non-fatal or fatal error.
  void recordError(Object error, StackTrace? stack, {bool fatal = false}) {
    final severity = fatal ? 'FATAL' : 'ERROR';
    // Exceptions can include a prompt, server response or credentials.
    // Only emit the type and a bounded trace in device release logs.
    final message =
        kDebugMode ? _scrubPii(error.toString()) : error.runtimeType;
    debugPrint('[CrashService] $severity: $message');
    if (stack != null) {
      final trace = stack.toString();
      debugPrint(kDebugMode
          ? _scrubPii(trace)
          : trace.split('\n').take(12).join('\n'));
    }
  }

  /// Records a Flutter framework error details object.
  void recordFlutterError(FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.dumpErrorToConsole(details);
    }
    recordError(details.exception, details.stack, fatal: false);
  }

  /// Adds a sanitized navigation or operational breadcrumb.
  void addBreadcrumb(String message) {
    final clean = _scrubPii(message);
    if (_breadcrumbs.length >= _maxBreadcrumbs) {
      _breadcrumbs.removeAt(0);
    }
    _breadcrumbs.add('${DateTime.now().toIso8601String()}: $clean');
  }

  /// Deep PII scrubbing utility: removes emails, phones, and IP addresses.
  static String _scrubPii(String input) {
    var result = input.replaceAll(_emailRegex, '[REDACTED_EMAIL]');
    result = result.replaceAll(_phoneRegex, '[REDACTED_PHONE]');
    result = result.replaceAll(_ipRegex, '[REDACTED_IP]');
    return result;
  }
}
