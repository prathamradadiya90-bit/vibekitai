import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class StudioBanner extends StatelessWidget {
  const StudioBanner({
    super.key,
    required this.title,
    required this.description,
    this.icon,
    this.contextLabel,
  });

  final String title;
  final String description;
  final IconData? icon;
  final String? contextLabel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final roomy = constraints.maxWidth >= 580;
      final artSize = roomy ? 112.0 : 64.0;
      final showArt = constraints.maxWidth >=
          360 * MediaQuery.textScalerOf(context).scale(1);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: context.isDarkMode ? const Color(0xFF25345D) : AppColors.ink,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: EdgeInsets.all(roomy ? 24 : 16),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  if (contextLabel != null) ...[
                    Text(contextLabel!,
                        style: const TextStyle(color: AppColors.lime)),
                    const SizedBox(height: 8),
                  ],
                  Text(title,
                      style: TextStyle(
                          fontFamily: 'Space Grotesk',
                          fontSize: roomy ? 40 : 26,
                          letterSpacing: -1.2,
                          height: 1.03,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  const SizedBox(height: 10),
                  Text(description,
                      style: const TextStyle(
                          color: Color(0xFFDFE7FF), height: 1.4)),
                ])),
            if (showArt) ...[
              const SizedBox(width: 12),
              Transform.rotate(
                  angle: -0.08,
                  child: Container(
                    width: artSize,
                    height: artSize,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(artSize * 0.28)),
                    child: icon == null
                        ? Image.asset(
                            'assets/art/chat-sculpture.png',
                            cacheWidth: (artSize * 3).ceil(),
                            excludeFromSemantics: true,
                          )
                        : Icon(icon,
                            color: AppColors.ink, size: artSize * 0.55),
                  )),
            ],
          ]),
        ),
      );
    });
  }
}
