/// Cleans raw chat snippets pasted from WhatsApp, iMessage, SMS, or Instagram DMs
/// without external permissions or invasive clipboard polling.
class ClipboardParser {
  ClipboardParser._();

  static final RegExp _bracketedWhatsAppPrefix = RegExp(
    r'^\[\d{1,4}[\/.-]\d{1,2}(?:[\/.-]\d{2,4})?,\s*\d{1,2}:\d{2}(?::\d{2})?(?:\s?[APap][Mm])?\]\s*',
  );

  static final RegExp _dashWhatsAppPrefix = RegExp(
    r'^\d{1,2}[\/.-]\d{1,2}[\/.-]\d{2,4},\s*\d{1,2}:\d{2}(?:\s?[APap][Mm])?\s*-\s*',
  );

  static final RegExp _standaloneTimeLine = RegExp(
    r'^(?:\d{1,2}:\d{2}(?::\d{2})?(?:\s?[APap][Mm])?|today|yesterday)$',
    caseSensitive: false,
  );

  static final RegExp _messengerStatusLine = RegExp(
    r'^(?:delivered|seen(?:\s+at.*)?|read(?:\s+\d.*)?|typing\.{0,3}|forwarded(?:\s+message)?|<media omitted>|this message was deleted\.?|messages and calls are end-to-end encrypted.*)$',
    caseSensitive: false,
  );

  static final RegExp _rawNoiseDetector = RegExp(
    r'(\[\d{1,4}[\/.-]\d{1,2}(?:[\/.-]\d{2,4})?,\s*\d{1,2}:\d{2}|^\d{1,2}[\/.-]\d{1,2}[\/.-]\d{2,4},\s*\d{1,2}:\d{2}\s*-|^(?:delivered|seen|read\s+\d|forwarded|<media omitted>)\b)',
    caseSensitive: false,
    multiLine: true,
  );

  /// Returns true if [raw] contains messenger export timestamps or delivery boilerplate.
  static bool needsCleanup(String raw) {
    if (raw.trim().isEmpty) return false;
    return _rawNoiseDetector.hasMatch(raw);
  }

  /// Removes timestamps, delivery indicators, and chat export clutter while
  /// keeping speaker labels and dialogue intact.
  static String cleanChatSnippet(String raw) {
    if (raw.trim().isEmpty) return '';

    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final cleanedLines = <String>[];

    for (final rawLine in normalized.split('\n')) {
      var line = rawLine.trim();
      if (line.isEmpty) continue;

      line = line.replaceFirst(_bracketedWhatsAppPrefix, '').trim();
      line = line.replaceFirst(_dashWhatsAppPrefix, '').trim();
      if (line.isEmpty) continue;

      if (_standaloneTimeLine.hasMatch(line) ||
          _messengerStatusLine.hasMatch(line)) {
        continue;
      }

      cleanedLines.add(line);
    }

    if (cleanedLines.isEmpty) {
      return raw.trim();
    }

    return cleanedLines.join('\n').trim();
  }
}
