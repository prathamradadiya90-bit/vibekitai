import 'package:flutter/material.dart';
import 'policy_reader.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PolicyReader(
      title: 'Terms of Service',
      heading: 'ReplyVibe AI (VibeKit AI) Terms of Service',
      detail: 'Last Updated: November 15, 2026',
      sections: [
        (
          '1. Acceptance of Terms',
          'By downloading, accessing, or using ReplyVibe AI / VibeKit AI, you agree to be bound by these Terms. If you do not agree, do not use the application.',
        ),
        (
          '2. Acceptable Use',
          'You agree not to use ReplyVibe AI / VibeKit AI to generate hate speech, threats, targeted harassment, sexually explicit materials, child sexual abuse material, deceptive impersonation, fraud, or illegal content. You remain solely responsible for any content you copy, post, or publish to third-party platforms.',
        ),
        (
          '3. AI Disclaimer & Content Accuracy',
          'Content generated in the app is created using artificial intelligence. Outputs may occasionally be inaccurate, humorous, or inappropriate for specific real-world contexts. We do not guarantee engagement, followers, views, or business outcomes.',
        ),
        (
          '4. Subscriptions, One-Time Passes & Support',
          'Pro subscriptions (auto-renewing) and one-time passes are billed through Google Play in accordance with Google Play Billing terms. You may cancel subscriptions anytime via your Google Play account settings. Support inquiries: support@vibekit.ai.',
        ),
      ],
    );
  }
}
