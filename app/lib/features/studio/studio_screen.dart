import 'package:flutter/material.dart';
import '../home/home_screen.dart';

export '../home/home_screen.dart' show StudioTab;

/// Unified Studio route delegates cleanly to the Composer-First Workspace
/// so `/studio?tab=...` and `/home` share one cohesive user experience.
class StudioScreen extends StatelessWidget {
  final String? initialTabId;
  final String? initialPrompt;
  final String? initialOption;
  final String? initialLanguage;
  final bool fromChallenge;

  const StudioScreen({
    super.key,
    this.initialTabId,
    this.initialPrompt,
    this.initialOption,
    this.initialLanguage,
    this.fromChallenge = false,
  });

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      initialTabId: initialTabId,
      initialPrompt: initialPrompt,
      initialOption: initialOption,
      initialLanguage: initialLanguage,
      fromChallenge: fromChallenge,
    );
  }
}
