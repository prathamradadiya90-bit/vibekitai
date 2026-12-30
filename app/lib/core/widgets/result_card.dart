import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../constants/app_colors.dart';
import '../constants/app_durations.dart';
import '../services/share_service.dart';
import 'dribbble_widgets.dart';
import 'report_ai_dialog.dart';

/// Soft rounded pastel Result Card with white pill actions & scalloped feel.
class ResultCard extends StatefulWidget {
  final String content;
  final String? subtitle;
  final String category;
  final bool isFavorite;
  final VoidCallback? onFavoriteToggle;
  final Widget? footer;
  final String? referralCode;
  final String? cardAuthor;
  final String? cardTemplateId;
  final double? cardAspectRatio;

  const ResultCard({
    super.key,
    required this.content,
    this.subtitle,
    required this.category,
    this.isFavorite = false,
    this.onFavoriteToggle,
    this.footer,
    this.referralCode,
    this.cardAuthor,
    this.cardTemplateId,
    this.cardAspectRatio,
  });

  @override
  State<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<ResultCard> {
  bool _copied = false;
  bool _isReported = false;

  @override
  void didUpdateWidget(covariant ResultCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content ||
        oldWidget.category != widget.category) {
      _copied = false;
      _isReported = false;
    }
  }

  Future<void> _handleCopy() async {
    await Clipboard.setData(ClipboardData(text: widget.content));
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _handleShare() {
    ShareService.shareText(
      ShareService.formatShareText(
        widget.content,
        referralCode: widget.referralCode,
      ),
    );
  }

  void _sendToCardMaker() {
    final defaultTemplate = switch (widget.category) {
      'vibe_check' => 'pastel_blush',
      'caption' => 'pastel_mist',
      _ => 'pastel_lavender',
    };
    context.push('/card-maker', extra: {
      'text': widget.content,
      if (widget.cardAuthor != null && widget.cardAuthor!.trim().isNotEmpty)
        'author': widget.cardAuthor!.trim(),
      'templateId': widget.cardTemplateId ?? defaultTemplate,
      if (widget.cardAspectRatio != null)
        'aspectRatio': widget.cardAspectRatio,
    });
  }

  Future<void> _showReportDialog() async {
    final reported = await showReportAiContentDialog(
      context,
      category: widget.category,
      content: widget.content,
    );
    if (reported && mounted) {
      setState(() => _isReported = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tint = switch (widget.category) {
      'vibe_check' => context.blushCard,
      'caption' => context.mistCard,
      _ => context.lavenderCard,
    };

    return AnimatedContainer(
      duration: AppDurations.fast,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _copied ? context.surfaceBg : tint,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: _copied ? AppColors.success : Colors.transparent,
          width: _copied ? 1.4 : 0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
            BlackStatPill(label: widget.subtitle!),
            const SizedBox(height: 12),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: SelectableText(
              widget.content,
              style: TextStyle(
                color: context.textPrimary,
                fontSize: 15,
                height: 1.55,
              ),
            ),
          ),
          if (widget.footer != null) ...[
            const SizedBox(height: 10),
            widget.footer!,
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _WhitePillBtn(
                icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
                label: _copied ? 'Copied' : 'Copy',
                color: _copied ? AppColors.success : context.textPrimary,
                onTap: _handleCopy,
              ),
              _WhitePillBtn(
                icon: Icons.ios_share_rounded,
                label: 'Share',
                color: context.textPrimary,
                onTap: _handleShare,
              ),
              _WhitePillBtn(
                icon: Icons.style_outlined,
                label: 'Make card',
                color: context.textPrimary,
                onTap: _sendToCardMaker,
              ),
              if (widget.onFavoriteToggle != null)
                IconButton(
                  tooltip: widget.isFavorite
                      ? 'Remove from favorites'
                      : 'Save to favorites',
                  onPressed: widget.onFavoriteToggle,
                  icon: Icon(widget.isFavorite
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded),
                  color: widget.isFavorite
                      ? AppColors.blushDeep
                      : context.textPrimary,
                ),
              IconButton(
                tooltip: _isReported ? 'Reported' : 'Report content',
                onPressed: _isReported ? null : _showReportDialog,
                icon: Icon(
                    _isReported ? Icons.flag_rounded : Icons.flag_outlined),
                color: context.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhitePillBtn extends StatelessWidget {
  const _WhitePillBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: context.surfaceBg,
        foregroundColor: color,
        minimumSize: const Size(48, 44),
      ),
      icon: Icon(icon, size: 16),
      label: Text(label),
    );
  }
}
