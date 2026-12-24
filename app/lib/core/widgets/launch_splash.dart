import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../constants/app_colors.dart';

/// Shows the launch artwork while preferences load, then reveals the router.
class LaunchSplash extends StatefulWidget {
  const LaunchSplash({super.key, required this.ready, required this.child});

  final bool ready;
  final Widget child;

  @override
  State<LaunchSplash> createState() => _LaunchSplashState();
}

class _LaunchSplashState extends State<LaunchSplash> {
  bool _finished = false;

  @override
  void didUpdateWidget(LaunchSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.ready) _finished = false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        ExcludeFocus(
          excluding: !_finished,
          child: ExcludeSemantics(excluding: !_finished, child: widget.child),
        ),
        if (!_finished)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: widget.ready ? 0 : 1),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 450),
            curve: const Interval(.5, 1, curve: Curves.easeOut),
            onEnd: () {
              if (widget.ready) setState(() => _finished = true);
            },
            builder: (context, opacity, child) => Opacity(
              opacity: opacity,
              child: child,
            ),
            child: const AbsorbPointer(child: _LaunchArtwork()),
          ),
      ],
    );
  }
}

class _LaunchArtwork extends StatelessWidget {
  const _LaunchArtwork();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: AppColors.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/art/chat-sculpture.png',
                    width: 96,
                    height: 96,
                    cacheWidth: 288,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    AppConfig.appName,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: AppColors.paper,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
