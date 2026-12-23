import '../../core/widgets/studio_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/analytics_service.dart';
import '../../core/widgets/dribbble_widgets.dart';
import '../../core/widgets/primary_button.dart';

/// Soft Pastel Automation Onboarding — dot-grid canvas, mixed-weight headlines,
/// pastel rounded preview cards, and pill progress meter.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  String _selectedTone = 'Witty';

  static const _repliesByTone = {
    'Witty': 'Depends — does this conversation come with a good story?',
    'Warm': 'I would love that. Tell me what time works best for you.',
    'Savage': 'Not ignoring, just maintaining an aura of mystery.',
    'Direct': 'Free after 7 PM. Let me know the place.',
  };

  Future<void> _completeOnboarding() async {
    final prefs = ref.read(preferencesServiceProvider);
    await prefs.setOnboardingCompleted(true);
    AnalyticsService.instance.logOnboardingComplete();
    if (mounted) {
      context.go('/home');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lastPage = _currentPage == 2;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.activeInk,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: context.activeOnInk,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('ReplyVibe AI',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  if (!lastPage)
                    SoftPillActionButton(
                      label: 'Skip',
                      icon: Icons.arrow_forward_rounded,
                      onTap: _completeOnboarding,
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: [
                  _buildPage(
                    title: 'Stuck on a reply?',
                    description:
                        'Try a tone below and see how the same message can sound different.',
                    child: _buildReplyPreview(),
                  ),
                  _buildPage(
                    title: 'Keep track of your credits.',
                    description:
                        'Your credits show how many more times you can ask for suggestions.',
                    icon: Icons.bolt_rounded,
                    child: Card(
                        child: ListTile(
                      leading: Icon(Icons.account_circle_outlined,
                          color: context.editorialAccent),
                      title: const Text('Account'),
                      subtitle: const Text(
                          'See your balance and daily streak in your account.'),
                    )),
                  ),
                  _buildPage(
                    title: 'Write in your natural voice.',
                    description:
                        'Choose a default language. You can change it while writing.',
                    icon: Icons.translate_rounded,
                    child: _buildLanguageChoice(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
              child: Column(
                children: [
                  SegmentedPillMeter(
                    progress: (_currentPage + 1) / 3,
                    activeColor: AppColors.periwinkle,
                    segments: 3,
                    height: 12,
                    gap: 6,
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: lastPage ? 'Get Started' : 'Continue',
                    icon: Icons.play_arrow_outlined,
                    onPressed: () {
                      if (lastPage) {
                        _completeOnboarding();
                      } else {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage({
    required String title,
    IconData? icon,
    required String description,
    required Widget child,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StudioBanner(title: title, description: description, icon: icon),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildReplyPreview() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.lavenderCard,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.surfaceBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 18,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              const BlackStatPill(label: 'Live Preview'),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '“Are you free later tonight?”',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _repliesByTone.keys.map((tone) {
              final selected = tone == _selectedTone;
              return InkWell(
                onTap: () => setState(() => _selectedTone = tone),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? context.activeInk : context.surfaceBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    tone,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color:
                          selected ? context.activeOnInk : context.textPrimary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Text(
                _repliesByTone[_selectedTone]!,
                key: ValueKey(_selectedTone),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  height: 1.48,
                  color: context.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageChoice() {
    final currentLanguage = ref.watch(languageProvider);
    const languages = ['English', 'Hindi', 'Hinglish', 'Gujarati'];
    return Column(
      children: [
        for (int i = 0; i < languages.length; i++) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: currentLanguage == languages[i]
                  ? context.activeInk
                  : context.neutralPill,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(languageProvider.notifier).setLanguage(languages[i]);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      Text(
                        languages[i],
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: currentLanguage == languages[i]
                              ? context.activeOnInk
                              : context.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        currentLanguage == languages[i]
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        size: 20,
                        color: currentLanguage == languages[i]
                            ? AppColors.periwinkle
                            : context.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
