import 'package:vibekit_ai/core/widgets/language_picker.dart';
import '../../core/widgets/studio_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
  int _selectedVibeSample = 0;

  static const _repliesByTone = {
    'Witty': 'Depends — does this conversation come with a good story?',
    'Warm': 'I would love that. Tell me what time works best for you.',
    'Savage': 'Not ignoring, just maintaining an aura of mystery.',
    'Direct': 'Free after 7 PM. Let me know the place.',
  };

  static const _vibeSamples = [
    (
      text: 'hey u up?',
      score: 34,
      badge: 'Low Effort',
      verdict: 'Reads vague and last-minute. Give yourself a better opening line.',
    ),
    (
      text: 'That cafe you mentioned is stuck in my head. Free Thursday?',
      score: 92,
      badge: 'Green Flag',
      verdict: 'Specific, warm, and confident. Easy to say yes to.',
    ),
  ];

  static const _languagePreviews = {
    'English': 'Smooth move — coffee on you this Friday?',
    'Hinglish': 'Smooth move yaar — is Friday coffee tumhari taraf se?',
    'Hindi': 'बढ़िया चाल है — इस शुक्रवार कॉफी तुम्हारी तरफ से?',
    'Gujarati': 'મસ્ત વાત છે — આ શુક્રવારે કોફી તારા તરફથી?',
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
                        'Tap a draft to preview Vibe Check. Daily credits reset free every day.',
                    icon: Icons.bolt_rounded,
                    child: _buildVibeDemoCard(),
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
            style: TextStyle(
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
                    style: TextStyle(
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
                style: TextStyle(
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

  Widget _buildVibeDemoCard() {
    final sample = _vibeSamples[_selectedVibeSample];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.blushCard,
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
                child: Icon(Icons.radar_rounded,
                    size: 19, color: context.textPrimary),
              ),
              const SizedBox(width: 10),
              BlackStatPill(label: '${sample.score}/100 · ${sample.badge}'),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (int i = 0; i < _vibeSamples.length; i++)
                ChoiceChip(
                  label: Text(i == 0 ? 'Dry draft' : 'Confident draft'),
                  showCheckmark: false,
                  selected: _selectedVibeSample == i,
                  selectedColor: context.activeInk,
                  backgroundColor: context.surfaceBg,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _selectedVibeSample == i
                        ? context.activeOnInk
                        : context.textPrimary,
                  ),
                  onSelected: (_) => setState(() => _selectedVibeSample = i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Column(
                key: ValueKey(_selectedVibeSample),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '“${sample.text}”',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedPillMeter(
                    progress: sample.score / 100,
                    activeColor: sample.score >= 70
                        ? AppColors.periwinkle
                        : AppColors.blushPink,
                    segments: 8,
                    height: 14,
                    gap: 4,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    sample.verdict,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 16, color: context.editorialAccent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '3 free AI generations daily + build streaks for bonus rewards.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageChoice() {
    final currentLanguage = ref.watch(languageProvider);
    final previewText = _languagePreviews[currentLanguage] ??
        'Write naturally in $currentLanguage — replies stay effortless.';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.mistCard,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BlackStatPill(label: '95 Languages'),
              const Spacer(),
              LanguagePicker(
                selectedLanguage: currentLanguage,
                onChanged: (language) =>
                    ref.read(languageProvider.notifier).setLanguage(language),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _languagePreviews.keys.map((lang) {
              final selected = lang == currentLanguage;
              return ChoiceChip(
                label: Text(lang),
                showCheckmark: false,
                selected: selected,
                selectedColor: context.activeInk,
                backgroundColor: context.surfaceBg,
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? context.activeOnInk : context.textPrimary,
                ),
                onSelected: (_) =>
                    ref.read(languageProvider.notifier).setLanguage(lang),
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
                previewText,
                key: ValueKey(currentLanguage),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  color: context.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Tap the language pill above anytime to search all 95 languages.',
            style: TextStyle(fontSize: 12, color: context.textSecondary),
          ),
        ],
      ),
    );
  }
}
