import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_durations.dart';
import '../../core/config/app_config.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/analytics_service.dart';
import '../../core/widgets/motion_widgets.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Interactive tone for Slide 0
  String _selectedTone = 'Savage';

  final Map<String, String> _repliesByTone = {
    'Savage': "Not ignoring, just maintaining an aura of mystery.",
    'Flirty': "For you? My schedule just magically cleared right up.",
    'Witty': "Depends... does this conversation come with a warm latte?",
    'Boss': "Reviewing priority requests now. Let's schedule for 8 PM.",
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
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar: Brand Pill + Skip Action
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withOpacity(0.35),
                          AppColors.accent.withOpacity(0.18),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.accent.withOpacity(0.4),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.coffee_rounded,
                          color: AppColors.accent,
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppConfig.appName.toUpperCase(),
                          style: TextStyle(
                            color: context.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_currentPage < 3)
                    TextButton(
                      onPressed: _completeOnboarding,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      ),
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          color: (Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.accentWarm
                                  : AppColors.primary)
                              .withOpacity(0.85),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Main Interactive Carousel
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: [
                  _buildReplyStudioSlide(context),
                  _buildCaptionLabSlide(context),
                  _buildCardMakerSlide(context),
                  _buildPrivacySlide(context),
                ],
              ),
            ),

            // Bottom Actions & Animated Progress Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Dynamic Capsule Page Indicator
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      4,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == index ? 28 : 8,
                        height: 7,
                        decoration: BoxDecoration(
                          gradient: _currentPage == index
                              ? AppColors.primaryGradient
                              : null,
                          color: _currentPage == index
                              ? null
                              : context.borderCol,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // High-End Pill CTA Button
                  TactileScale(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Container(
                        width: double.infinity,
                        height: 54,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: AppColors.accent.withOpacity(0.4),
                            width: 1.2,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(28),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              if (_currentPage < 3) {
                                _pageController.nextPage(
                                  duration: AppDurations.medium,
                                  curve: AppCurves.espressoPour,
                                );
                              } else {
                                _completeOnboarding();
                              }
                            },
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _currentPage < 3 ? 'Continue' : 'Get Started — Free',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    _currentPage < 3
                                        ? Icons.arrow_forward_rounded
                                        : Icons.auto_awesome_rounded,
                                    color: AppColors.accentWarm,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  if (_currentPage == 3) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Free to use • No credit card required',
                      style: TextStyle(
                        color: context.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // SLIDE 0: Reply Studio (Interactive Chat Simulation)
  // -------------------------------------------------------------
  Widget _buildReplyStudioSlide(BuildContext context) {
    final isDark = context.isDarkMode;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 8),

          // Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.accent.withOpacity(0.4)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chat_bubble_outline_rounded, color: AppColors.accentWarm, size: 13),
                SizedBox(width: 6),
                Text(
                  'Reply Studio',
                  style: TextStyle(
                    color: AppColors.accentWarm,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Clever Replies in Seconds',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
              letterSpacing: -0.5,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Turn dry, awkward or tricky texts into witty, flirty, or savage responses with one tap.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.textSecondary,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 20),

          // Interactive Phone Chat Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceCard,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: context.borderCol,
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Mini Chat Header
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        gradient: AppColors.accentGradient,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Text(
                          'S',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sarah',
                            style: TextStyle(
                              color: context.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const Text(
                            'Active now',
                            style: TextStyle(
                              color: AppColors.accentWarm,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: context.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '10:42 PM',
                        style: TextStyle(color: context.textMuted, fontSize: 10),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Inbound Message Bubble
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 280),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.surfaceElevatedDark : const Color(0xFFEDE4D8),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomRight: Radius.circular(18),
                        bottomLeft: Radius.circular(4),
                      ),
                      border: Border.all(color: context.borderCol),
                    ),
                    child: Text(
                      'Leaving me on read again? What are you doing tonight?',
                      style: TextStyle(
                        color: context.textPrimary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Live Tone Selector Chips
                Row(
                  children: [
                    Text(
                      'Select Tone:',
                      style: TextStyle(
                        color: context.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: ['Savage', 'Flirty', 'Witty', 'Boss'].map((tone) {
                            final isSelected = _selectedTone == tone;
                            return TactileScale(
                              pressedScale: 0.94,
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedTone = tone);
                                },
                                child: AnimatedContainer(
                                  duration: AppDurations.fast,
                                  curve: AppCurves.espressoPour,
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                        : context.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.accent
                                          : context.borderCol,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        tone == 'Savage'
                                            ? Icons.local_fire_department_rounded
                                            : tone == 'Flirty'
                                                ? Icons.auto_awesome_rounded
                                                : tone == 'Witty'
                                                    ? Icons.coffee_rounded
                                                    : Icons.work_outline_rounded,
                                        size: 12,
                                        color: isSelected ? Colors.white : AppColors.accent,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        tone,
                                        style: TextStyle(
                                          color: isSelected ? Colors.white : context.textSecondary,
                                          fontSize: 11,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Outbound AI Generated Bubble with Morph Transition
                Align(
                  alignment: Alignment.centerRight,
                  child: AnimatedContainer(
                    duration: AppDurations.normal,
                    curve: AppCurves.espressoPour,
                    constraints: const BoxConstraints(maxWidth: 300),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomLeft: Radius.circular(18),
                        bottomRight: Radius.circular(4),
                      ),
                      border: Border.all(color: AppColors.accent.withOpacity(0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.coffee_rounded, color: AppColors.accentWarm, size: 12),
                            const SizedBox(width: 4),
                            Text(
                              '${AppConfig.appName} • $_selectedTone',
                              style: const TextStyle(
                                color: AppColors.accentWarm,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        AnimatedSwitcher(
                          duration: AppDurations.fast,
                          switchInCurve: AppCurves.espressoPour,
                          child: Text(
                            _repliesByTone[_selectedTone] ?? '',
                            key: ValueKey<String>(_selectedTone),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Live Hint Pill
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.touch_app_outlined, size: 12, color: context.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          'Tap the tone pills above to test live',
                          style: TextStyle(color: context.textMuted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // SLIDE 1: Caption Lab (Viral Feed Simulator)
  // -------------------------------------------------------------
  Widget _buildCaptionLabSlide(BuildContext context) {
    final isDark = context.isDarkMode;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.accent.withOpacity(0.4)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, color: AppColors.accentWarm, size: 13),
                SizedBox(width: 6),
                Text(
                  'Caption Lab',
                  style: TextStyle(
                    color: AppColors.accentWarm,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Viral Captions & Reel Hooks',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
              letterSpacing: -0.5,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Generate scroll-stopping hooks, high-converting CTAs, and tailored hashtags for Instagram & Shorts.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.textSecondary,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 20),

          // Creator Mock Post Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceCard,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: context.borderCol,
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        gradient: AppColors.accentGradient,
                        shape: BoxShape.circle,
                      ),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: context.surfaceCard,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person, color: AppColors.accentWarm, size: 18),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '@yourbrand • Reel Hook',
                            style: TextStyle(
                              color: context.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Instagram Reels & Shorts',
                            style: TextStyle(color: context.textMuted, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.accent.withOpacity(0.4)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.local_fire_department_rounded, color: AppColors.accent, size: 12),
                          SizedBox(width: 2),
                          Text(
                            'Hook Formula',
                            style: TextStyle(
                              color: AppColors.accent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surfaceElevatedDark : const Color(0xFFEDE4D8),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '“Stop writing boring captions in 2026! Here is the 3-second psychology trick that gets viewers to watch until the very end...”',
                        style: TextStyle(
                          color: context.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '#ViralHooks #ContentStrategy #CreatorTips #ReplyVibeAI',
                        style: TextStyle(
                          color: isDark ? AppColors.accentWarm : AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Creator Action Strip (honest labels instead of fake vanity counts)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMetricItem(context, Icons.favorite_border_rounded, 'Save', const Color(0xFFC2410C)),
                    _buildMetricItem(context, Icons.chat_bubble_outline_rounded, 'Reply', AppColors.accent),
                    _buildMetricItem(context, Icons.send_outlined, 'Share', const Color(0xFF2E7D32)),
                    _buildMetricItem(context, Icons.copy_rounded, 'Copy', AppColors.accentWarm),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem(BuildContext context, IconData icon, String count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 4),
        Text(
          count,
          style: TextStyle(
            color: context.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // SLIDE 2: Card & Meme Maker (Aesthetic Canvas)
  // -------------------------------------------------------------
  Widget _buildCardMakerSlide(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.accent.withOpacity(0.4)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.palette_rounded, color: AppColors.accentWarm, size: 13),
                SizedBox(width: 6),
                Text(
                  'Local-First Card Studio',
                  style: TextStyle(
                    color: AppColors.accentWarm,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Stunning Cards & Memes',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
              letterSpacing: -0.5,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Turn quotes and thoughts into high-res story cards locally with multi-language support (English, Hindi & Gujarati).',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.textSecondary,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 20),

          // Mini Aesthetic Card Canvas
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.cardGlowGradient,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.accent.withOpacity(0.45),
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'DAILY VIBE • WARM ROAST',
                    style: TextStyle(
                      color: AppColors.accentWarm,
                      fontSize: 10,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  '“The vibe speaks before you do.”',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.italic,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildPillTag(context, Icons.palette_outlined, '14 Templates'),
                    _buildPillTag(context, Icons.translate_rounded, 'Hindi & Gujarati'),
                    _buildPillTag(context, Icons.bolt_rounded, 'Offline Fallback'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillTag(BuildContext context, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: context.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderCol),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.accentWarm),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.accentWarm,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // SLIDE 3: Privacy & Responsible AI (Apple-Style Trust)
  // -------------------------------------------------------------
  Widget _buildPrivacySlide(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.success.withOpacity(0.4)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_rounded, color: Color(0xFF66BB6A), size: 13),
                SizedBox(width: 6),
                Text(
                  'Privacy & Trust First',
                  style: TextStyle(
                    color: Color(0xFF66BB6A),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Private & Responsible AI',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
              letterSpacing: -0.5,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Experience next-gen AI creativity without ever compromising your privacy or personal conversations.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.textSecondary,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 20),

          // 3 Trust Certification Cards
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceCard,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: context.borderCol,
                width: 1.2,
              ),
            ),
            child: Column(
              children: [
                _buildTrustRow(
                  context: context,
                  icon: Icons.lock_rounded,
                  color: const Color(0xFF66BB6A),
                  title: 'No Account Required',
                  desc: 'Prompts are transmitted over HTTPS without saving personal chat logs.',
                ),
                Divider(height: 20, color: context.borderCol),
                _buildTrustRow(
                  context: context,
                  icon: Icons.bolt_rounded,
                  color: AppColors.accent,
                  title: 'Local-First Rendering',
                  desc: 'Quote & meme cards are created and saved directly on your device GPU.',
                ),
                Divider(height: 20, color: context.borderCol),
                _buildTrustRow(
                  context: context,
                  icon: Icons.verified_user_rounded,
                  color: AppColors.accentWarm,
                  title: 'Play Store Data Safety',
                  desc: 'Full compliance with Google Play Developer Privacy standards.',
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Preferred AI Language Personalization
          Consumer(
            builder: (context, widgetRef, _) {
              final currentLang = widgetRef.watch(languageProvider);
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.surfaceCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose Your AI Language',
                      style: TextStyle(
                        color: context.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: ['English', 'Hindi', 'Hinglish', 'Gujarati'].map((lang) {
                        final selected = currentLang == lang;
                        return ChoiceChip(
                          selected: selected,
                          label: Text(lang, style: const TextStyle(fontSize: 12)),
                          onSelected: (v) {
                            if (v) {
                              HapticFeedback.selectionClick();
                              widgetRef.read(languageProvider.notifier).setLanguage(lang);
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTrustRow({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String desc,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: context.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: TextStyle(
                  color: context.textSecondary,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
