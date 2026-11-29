import 'package:flutter/material.dart';
import '../storage/preferences_service.dart';
import 'review_prompt_service.dart';

class ReviewService {
  final PreferencesService _prefs;

  ReviewService(this._prefs);

  /// Called after a successful generation. Delegates to [ReviewPromptService]
  /// after 3 generations so review prompts share one consistent 90-day cooldown.
  Future<void> checkAndPromptReview(BuildContext context) async {
    final count = await _prefs.incrementSuccessfulGenerations();
    if (count == 3 && !_prefs.hasPromptedReview()) {
      await _prefs.setPromptedReview(true);
      if (context.mounted) {
        await ReviewPromptService.instance
            .showReviewDialog(context, source: '3rd_generation');
      }
    }
  }
}
