import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../config/app_config.dart';

class ShareService {
  ShareService._();

  /// Builds a clean Google Play store link with an optional public referral code.
  /// Never embed private installation UUIDs into outward share links.
  static String buildReferralLink(String? referralCode) {
    if (referralCode == null || referralCode.trim().isEmpty) {
      return 'https://play.google.com/store/apps/details?id=${AppConfig.androidPackageId}';
    }
    final clean = Uri.encodeQueryComponent(referralCode.trim());
    return 'https://play.google.com/store/apps/details?id=${AppConfig.androidPackageId}&referrer=ref_$clean';
  }

  /// Appends viral referral footer to shared text.
  /// Strictly accepts public referral codes only — never private installation UUIDs.
  static String formatShareText(String text, {String? referralCode}) {
    final link = buildReferralLink(referralCode);
    return '$text\n\nMade with ${AppConfig.appName} — Free on Google Play: $link';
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

  /// Triggers Android's native share sheet with text and optional public referral footer.
  static Future<void> shareText(String text,
      {String? subject, String? referralCode}) async {
    final body = referralCode != null
        ? formatShareText(text, referralCode: referralCode)
        : text;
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
    String? referralCode,
    Uint8List? imageBytes,
  }) async {
    final formattedCaption = text != null
        ? (referralCode != null
            ? formatShareText(text, referralCode: referralCode)
            : text)
        : (referralCode != null
            ? 'Created with ${AppConfig.appName}: ${buildReferralLink(referralCode)}'
            : 'Created with ${AppConfig.appName}');

    if (kIsWeb) {
      Uint8List? effectiveBytes = imageBytes;
      if (effectiveBytes == null &&
          filePath.startsWith('data:image/png;base64,')) {
        try {
          effectiveBytes =
              base64Decode(filePath.substring('data:image/png;base64,'.length));
        } catch (_) {}
      }
      if (effectiveBytes != null) {
        await Share.shareXFiles(
          [
            XFile.fromData(effectiveBytes,
                mimeType: 'image/png', name: 'replyvibe_card.png')
          ],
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
