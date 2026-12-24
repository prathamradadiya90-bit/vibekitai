import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../providers/streak_provider.dart';

class GenerationStreakOverlay extends ConsumerStatefulWidget {
  const GenerationStreakOverlay({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<GenerationStreakOverlay> createState() =>
      _GenerationStreakOverlayState();
}

class _GenerationStreakOverlayState
    extends ConsumerState<GenerationStreakOverlay> {
  GenerationStreakReward? _reward;

  @override
  Widget build(BuildContext context) {
    ref.listen(generationStreakRewardProvider, (_, reward) {
      setState(() => _reward = reward);
    });

    final reward = _reward;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (reward != null)
          Positioned(
            top: 0,
            left: 16,
            right: 16,
            child: SafeArea(
              bottom: false,
              minimum: const EdgeInsets.only(top: 12),
              child: IgnorePointer(
                child: Center(
                  child: _StreakPopIn(
                    key: ObjectKey(reward),
                    reward: reward,
                    onEnd: () => setState(() => _reward = null),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StreakPopIn extends StatelessWidget {
  const _StreakPopIn({
    super.key,
    required this.reward,
    required this.onEnd,
  });

  final GenerationStreakReward reward;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final dayLabel = switch (reward.days) {
      0 => 'Generation complete',
      1 => '1 day streak',
      _ => '${reward.days} day streak',
    };
    final xpLabel = reward.xp > 0 ? '+${reward.xp} XP' : null;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1800),
      onEnd: onEnd,
      builder: (context, time, _) {
        final enter =
            const Interval(0, .18, curve: Curves.easeOut).transform(time);
        final exit =
            const Interval(.76, 1, curve: Curves.easeIn).transform(time);
        final flameScale = TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 1, end: 1.35), weight: 1),
          TweenSequenceItem(tween: Tween(begin: 1.35, end: 1), weight: 1),
        ]).transform(const Interval(0, .42).transform(time));

        return Opacity(
          opacity: reduceMotion ? 1 : enter * (1 - exit),
          child: Transform.translate(
            offset: Offset(0, reduceMotion ? 0 : -8 * (1 - enter)),
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: context.surfaceBg,
                elevation: 5,
                shape:
                    StadiumBorder(side: BorderSide(color: context.borderCol)),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: reduceMotion ? 1 : flameScale,
                        child: const Icon(Icons.local_fire_department_rounded,
                            color: AppColors.emberOrange, size: 22),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(dayLabel,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      if (xpLabel != null) ...[
                        const SizedBox(width: 10),
                        Transform.scale(
                          scale: reduceMotion ? 1 : .8 + .2 * enter,
                          child: Text(xpLabel),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
