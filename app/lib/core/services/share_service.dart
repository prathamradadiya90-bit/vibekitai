import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../config/app_config.dart';

class ShareService {
  ShareService._();

  /// Builds a viral Google Play referral link tied to the user's installation id.
  static String buildReferralLink(String? installationId) {
    if (installationId == null || installationId.isEmpty) {
      return 'https://play.google.com/store/apps/details?id=${AppConfig.androidPackageId}';
    }
    return 'https://play.google.com/store/apps/details?id=${AppConfig.androidPackageId}&referrer=ref_$installationId';
  }

  /// Appends viral referral footer to shared text.
  static String formatShareText(String text, {String? installationId}) {
    final link = buildReferralLink(installationId);
    return '$text\n\nMade with ${AppConfig.appName} — Get it on Google Play: $link';
  }

  /// Copies text to system clipboard and shows a snackbar confirmation.
  static Future<void> copyToClipboard(BuildContext context, String text,
      {String? message}) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message ?? 'Copied to clipboard!'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Triggers Android's native share sheet with text and optional referral footer.
  static Future<void> shareText(String text, {String? subject, String? installationId}) async {
    final body = installationId != null ? formatShareText(text, installationId: installationId) : text;
    await Share.share(
      body,
      subject: subject ?? 'Created with ${AppConfig.appName}',
    );
  }

  /// Triggers native share sheet with an exported image file or raw bytes.
  /// Works safely on Android, iOS, and Web.
  static Future<void> shareImage(
    String filePath, {
    String? text,
    String? installationId,
    Uint8List? imageBytes,
  }) async {
    final formattedCaption = text != null
        ? (installationId != null ? formatShareText(text, installationId: installationId) : text)
        : (installationId != null
            ? 'Created with ${AppConfig.appName}: ${buildReferralLink(installationId)}'
            : 'Created with ${AppConfig.appName}');

    if (kIsWeb) {
      Uint8List? effectiveBytes = imageBytes;
      if (effectiveBytes == null && filePath.startsWith('data:image/png;base64,')) {
        try {
          effectiveBytes = base64Decode(filePath.substring('data:image/png;base64,'.length));
        } catch (_) {}
      }
      if (effectiveBytes != null) {
        await Share.shareXFiles(
          [XFile.fromData(effectiveBytes, mimeType: 'image/png', name: 'vibekit_card.png')],
          text: formattedCaption,
        );
      } else {
        await shareText(formattedCaption);
      }
      return;
    }

    final file = File(filePath);
    if (!file.existsSync()) {
      await shareText(formattedCaption);
      return;
    }
    final xFile = XFile(filePath);
    await Share.shareXFiles(
      [xFile],
      text: formattedCaption,
    );
  }
}
