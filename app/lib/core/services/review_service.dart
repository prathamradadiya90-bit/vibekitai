import 'package:flutter/material.dart';
import '../storage/preferences_service.dart';
import 'review_prompt_service.dart';

class ReviewService {
  final PreferencesService _prefs;

  ReviewService(this._prefs);

  /// Called after a successful generation. Delegates to [ReviewPromptService]
  /// so positive-moment prompts share its 90-day cooldown and stop once a user rates.
  Future<void> checkAndPromptReview(BuildContext context) async {
    await _prefs.incrementSuccessfulGenerations();
    if (!context.mounted) return;
    await ReviewPromptService.instance.onGenerationCompleted(context);
  }
}
