import 'package:flutter/material.dart';
import 'policy_reader.dart';

class AiDisclosureScreen extends StatelessWidget {
  const AiDisclosureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PolicyReader(
      title: 'AI & Safety Disclosure',
      heading: 'AI Processing & Safety Disclosures',
      detail: 'How AI works inside ReplyVibe AI',
      sections: [
        (
          '1. Generative AI Technology',
          'ReplyVibe AI utilizes Large Language Models (configured AI inference providers including NVIDIA-hosted models and Google Gemini reliability fallbacks) to analyze your inputs and propose creative replies, captions, bios, and vibe checks.',
        ),
        (
          '2. Accuracy & Hallucinations',
          'AI models generate synthetic text probabilistically. As a result, suggestions may contain factual inaccuracies, unintended tones, or contextual misinterpretations. Always review and edit suggested replies or captions before sending them to colleagues, friends, or posting them online.',
        ),
        (
          '3. Safety Filters & Moderation',
          'To maintain a safe environment, our backend applies automated content safety filters that block harmful, harassing, discriminatory, sexually explicit, and abusive content. Requests that violate safety policies will be declined automatically.',
        ),
        (
          '4. Confidentiality & Privacy Warning',
          'Never paste confidential credentials, banking information, passwords, secret keys, or private medical details into the app. Prompts are transmitted for processing and should not contain sensitive personal identifiers.',
        ),
        (
          '5. In-App Reporting & Moderation',
          'In full compliance with Google Play Generative AI policies, every generated suggestion card includes an in-app flag/report button. If you encounter any output that is offensive, harmful, sexually explicit, or misleading, tap the flag icon to report it immediately. Reports directly inform our continuous safety filtering.',
        ),
      ],
    );
  }
}
