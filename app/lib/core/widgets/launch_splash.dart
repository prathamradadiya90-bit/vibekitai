import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../constants/app_colors.dart';

/// Keeps the router mounted while the launch artwork plays once.
class LaunchSplash extends StatefulWidget {
  const LaunchSplash({super.key, required this.child});

  final Widget child;

  @override
  State<LaunchSplash> createState() => _LaunchSplashState();
}

class _LaunchSplashState extends State<LaunchSplash>
    with SingleTickerProviderStateMixin {
  late final _timeline = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) setState(() {});
    });

  late final _entrance = _timeline.drive(
    CurveTween(curve: const Interval(0, .55, curve: Curves.easeInOutSine)),
  );
  late final _rise = _entrance.drive(
    Tween<Offset>(begin: const Offset(0, .055), end: Offset.zero),
  );
  late final _scale = _entrance.drive(Tween<double>(begin: .96, end: 1));
  late final _wordmark = _timeline.drive(
    CurveTween(curve: const Interval(.08, .54, curve: Curves.easeInOutSine)),
  );
  late final _splashOpacity = _timeline
      .drive(CurveTween(
          curve: const Interval(.60, 1, curve: Curves.easeInOutSine)))
      .drive(Tween<double>(begin: 1, end: 0));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _timeline.value = 1;
    } else if (_timeline.isDismissed) {
      _timeline.forward();
    }
  }

  @override
  void dispose() {
    _timeline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finished = _timeline.isCompleted;
    return Stack(fit: StackFit.expand, children: [
      ExcludeFocus(
        excluding: !finished,
        child: ExcludeSemantics(excluding: !finished, child: widget.child),
      ),
      if (!finished)
        AbsorbPointer(
          child: Semantics(
            label: AppConfig.appName,
            child: ExcludeSemantics(
              child: FadeTransition(
                opacity: _splashOpacity,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -.18),
                      radius: .9,
                      colors: [
                        Color(0xFF354B84),
                        AppColors.ink,
                        AppColors.charcoal
                      ],
                    ),
                  ),
                  child: SafeArea(
                    minimum: const EdgeInsets.all(24),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SlideTransition(
                          position: _rise,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FadeTransition(
                                opacity: _entrance,
                                child: ScaleTransition(
                                  scale: _scale,
                                  child: Image.asset(
                                      'assets/art/chat-sculpture.png',
                                      width: 170,
                                      height: 170),
                                ),
                              ),
                              const SizedBox(height: 14),
                              FadeTransition(
                                opacity: _wordmark,
                                child: const Text(
                                  AppConfig.appName,
                                  style: TextStyle(
                                    fontSize: 38,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.6,
                                    color: AppColors.paper,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
