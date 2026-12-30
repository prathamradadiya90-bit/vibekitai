import '../../core/widgets/workspace_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/providers/app_providers.dart';

class HelpSupportScreen extends ConsumerStatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  ConsumerState<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends ConsumerState<HelpSupportScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  final List<Map<String, String>> _faqs = [
    {
      'category': 'Credits & Free Tier',
      'question': 'How do daily AI credits work?',
      'answer':
          'Every user receives 3 free AI credits every day at 00:00 UTC. Each credit allows you to generate context-aware replies, viral captions, or creative bios. Unused daily credits do not roll over.',
    },
    {
      'category': 'Credits & Free Tier',
      'question': 'How do I unlock bonus credits for free?',
      'answer':
          'You can watch up to 2 voluntary rewarded video ads per day to unlock +3 bonus AI credits each time (+6 extra credits daily). You can also refer friends to earn +2 bonus credits per referral!',
    },
    {
      'category': 'ReplyVibe Pro & Lifetime',
      'question': 'What are the benefits of ReplyVibe Pro & Lifetime VIP?',
      'answer':
          'Pro and Lifetime VIP members enjoy a 100% ad-free experience, watermark-free high-resolution card exports, 200 monthly AI credits, and full access to all designer card templates.',
    },
    {
      'category': 'ReplyVibe Pro & Lifetime',
      'question': 'How do I manage or cancel my Google Play subscription?',
      'answer':
          'You can manage or cancel your subscription at any time via the Google Play Store app > Profile Icon > Payments & subscriptions > Subscriptions. Cancellation takes effect at the end of the current billing cycle.',
    },
    {
      'category': 'ReplyVibe Pro & Lifetime',
      'question': 'Can I restore my purchase on a new phone?',
      'answer':
          'Yes! Log in with the same Google Play account on your new device and tap "Restore Purchases" in Settings or on the Pro Paywall screen. Your entitlements will synchronize automatically.',
    },
    {
      'category': 'Streaks & Gamification',
      'question': 'What keeps my creative streak alive?',
      'answer':
          'Generating a reply, caption, bio, or vibe check before 00:00 UTC extends your daily streak. Challenges and card exports also earn bonus XP to level up your Creator Rank!',
    },
    {
      'category': 'Streaks & Gamification',
      'question': 'What is a Streak Freeze?',
      'answer':
          'A Streak Freeze automatically protects your consecutive days if you miss a day. Free users can hold up to 2 freezes, and Pro members get automatic weekly freeze refills.',
    },
    {
      'category': 'Privacy & Data Protection',
      'question':
          'Are my private messages or generated cards stored on your servers?',
      'answer':
          'No persistent chat transcripts are saved. Prompts are transmitted over HTTPS to our backend and configured AI inference providers (such as NVIDIA-hosted and Google Gemini fallback models); short-lived idempotency retry responses automatically expire and are purged within 24 hours. Past creations are saved locally on your device SQLite storage.',
    },
    {
      'category': 'Privacy & Data Protection',
      'question': 'How can I permanently delete all my data?',
      'answer':
          'Navigate to Settings > Support & Data Controls > "Delete My Data". This clears your local history, cached tokens, and dispatches a permanent purge request to our server to erase your installation record.',
    },
  ];

  Future<void> _openPlaySubscriptions() async {
    final uri = Uri.parse(AppConfig.playSubscriptionsUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _showFeedbackModal() {
    final controller = TextEditingController();
    bool isSending = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => PopScope(
          canPop: !isSending,
          child: AlertDialog(
          title: const Text('Contact Support'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Need assistance or have a bug to report? Send a message directly to our engineering team.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  hintText: 'Describe your issue or question...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSending ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSending
                  ? null
                  : () async {
                      final text = controller.text.trim();
                      if (text.length < 3) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Please provide at least 3 characters.'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                        return;
                      }
                      setModalState(() => isSending = true);
                      final messenger = ScaffoldMessenger.of(context);
                      final navigator = Navigator.of(dialogCtx);
                      try {
                        final client = ref.read(apiClientProvider);
                        await client.sendFeedback(text);
                        if (dialogCtx.mounted) navigator.pop();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Message sent! Our team will review your report.'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } catch (e) {
                        try {
                          setModalState(() => isSending = false);
                        } catch (_) {}
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Failed to deliver message: $e'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              child: isSending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Send Message'),
            ),
          ],
          ),
        ),
      ),
    ).whenComplete(() => controller.dispose());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchQuery.toLowerCase().trim();
    final filteredFaqs = query.isEmpty
        ? _faqs
        : _faqs.where((f) {
            return f['question']!.toLowerCase().contains(query) ||
                f['answer']!.toLowerCase().contains(query) ||
                f['category']!.toLowerCase().contains(query);
          }).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg =
        isDark ? AppColors.backgroundDark : AppColors.backgroundLight;
    final textCol = isDark ? Colors.white : AppColors.textPrimaryLight;
    final textMutedCol = isDark ? Colors.white60 : AppColors.textSecondaryLight;
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.surfaceCardLight;
    final faqCardBg =
        isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight;
    final borderCol = isDark ? AppColors.borderDark : AppColors.borderLight;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: const WorkspaceTitle('Help & Support', Icons.help_outline_rounded),
        centerTitle: false,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color:
                isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
          ),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Find an answer',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'Search answers, billing, credits...',
                prefixIcon: const Icon(Icons.search_rounded,
                    color: AppColors.primaryLight),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
            ),

            const SizedBox(height: 20),

            // Quick Support Actions Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.headset_mic_rounded,
                          color:
                              isDark ? AppColors.accentWarm : AppColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Need Direct Help?',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: textCol,
                              ),
                            ),
                            Text(
                              'Our support team is ready to assist you.',
                              style:
                                  TextStyle(fontSize: 12, color: textMutedCol),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textCol,
                            side: BorderSide(color: borderCol),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon:
                              const Icon(Icons.mail_outline_rounded, size: 16),
                          label: const Text('Contact Support',
                              style: TextStyle(fontSize: 12)),
                          onPressed: _showFeedbackModal,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark
                                ? AppColors.accentWarm
                                : AppColors.primary,
                            side: BorderSide(
                              color: isDark
                                  ? AppColors.accentWarm
                                  : AppColors.primary,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.shop_two_rounded, size: 16),
                          label: const Text('Manage Billing',
                              style: TextStyle(fontSize: 12)),
                          onPressed: _openPlaySubscriptions,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // FAQs List Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Frequently Asked Questions',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textCol,
                  ),
                ),
                Text(
                  '${filteredFaqs.length} topics',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white54 : AppColors.textMutedLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (filteredFaqs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.search_off_rounded,
                          size: 48, color: textMutedCol),
                      const SizedBox(height: 10),
                      Text('No matching questions found for "$_searchQuery"',
                          style: TextStyle(color: textMutedCol, fontSize: 13)),
                    ],
                  ),
                ),
              )
            else
              ...filteredFaqs.map((faq) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: faqCardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: borderCol),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      title: Text(
                        faq['question']!,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textCol,
                        ),
                      ),
                      subtitle: Text(
                        faq['category']!,
                        style: TextStyle(
                          fontSize: 11,
                          color:
                              isDark ? AppColors.accentWarm : AppColors.primary,
                        ),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(
                              left: 16, right: 16, bottom: 16),
                          child: Text(
                            faq['answer']!,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.8)
                                  : AppColors.textPrimaryLight,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ),
                );
              }),

            const SizedBox(height: 20),

            // Legal & Transparency Links
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Policies & Declarations',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: textMutedCol),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      Icons.shield_outlined,
                      size: 20,
                      color: isDark ? AppColors.accentWarm : AppColors.primary,
                    ),
                    title: const Text('Privacy Policy'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => context.push('/privacy-policy'),
                  ),
                  Divider(height: 1, color: borderCol),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      Icons.description_outlined,
                      size: 20,
                      color: isDark ? AppColors.accentWarm : AppColors.primary,
                    ),
                    title: const Text('Terms of Service'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => context.push('/terms-of-service'),
                  ),
                  Divider(height: 1, color: borderCol),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      Icons.auto_awesome_outlined,
                      size: 20,
                      color: isDark ? AppColors.accentWarm : AppColors.primary,
                    ),
                    title: const Text('AI Processing & Accuracy Disclosure'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () => context.push('/ai-disclosure'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      ),
    );
  }
}
