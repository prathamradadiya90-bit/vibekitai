import 'package:flutter/material.dart';
import 'policy_reader.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PolicyReader(
      title: 'Privacy Policy',
      heading: 'ReplyVibe AI (VibeKit AI) Privacy Policy',
      detail: 'Effective Date: November 15, 2026',
      sections: [
        (
          '1. Overview',
          'ReplyVibe AI / VibeKit AI ("we", "our", or "app") is designed with a privacy-first architecture. We do not require account registration, email addresses, phone numbers, or social media logins.',
        ),
        (
          '2. Information We Process',
          '• Pseudonymous Installation ID: A random UUID stored locally on your device to manage daily credits, streaks, referral bonuses, subscriptions, and abuse prevention.\n'
              '• Quick Chat Bubble: You can allow a movable shortcut over other apps. It does not monitor chats, typing, or the clipboard. Opening Quick Reply from the bubble or keyboard previews copied text once. “Reply with ReplyVibe” uses your selection instead. Only Generate sends the message to our AI service. Quick replies are excluded from local History. Copy puts a reply on the system clipboard. Stop the bubble in Settings or from its notification.\n'
              '• AI Input & Retry Cache: Text prompts submitted to Studio features are sent via TLS encryption to Google Gemini (and configured AI fallback providers). We do not store personal chat logs; temporary idempotency retry responses expire and are purged automatically within 24 hours. Anonymized non-text telemetry (category, tone, latency, status) and voluntary feedback/content reports are recorded for service reliability and safety moderation.\n'
              '• Local Storage: Your saved creations, favorites, and exported cards stay locally on your device.\n'
              '• Advertising & Billing: Free-tier ads use Google AdMob (which may process Advertising ID and Server-Side Verification tokens). In-app purchases are handled via Google Play Billing.',
        ),
        (
          '3. Third-Party Services',
          '• Google Gemini & AI Inference Providers: Process short user prompts to generate replies, captions, bios, and vibe checks.\n'
              '• Google AdMob: Displays banner and optional rewarded ads to free users.\n'
              '• Google Play Billing & Play Integrity: Processes purchases, subscription status, and device integrity checks.',
        ),
        (
          '4. Your Rights, Data Deletion & Contact',
          'You can clear all local history and immediately delete all associated cloud installation, streak, feedback, and usage records anytime via Settings -> "Delete My Data", or by emailing privacy@vibekit.ai.',
        ),
      ],
    );
  }
}
