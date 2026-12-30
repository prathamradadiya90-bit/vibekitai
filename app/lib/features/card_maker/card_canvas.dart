import 'package:flutter/material.dart';
import '../../core/constants/app_durations.dart';
import 'card_templates.dart';

/// Soft Pastel Dot-Grid Card Canvas matching the Dribbble rounded card UI.
class CardCanvas extends StatelessWidget {
  final GlobalKey repaintKey;
  final String text;
  final String? author;
  final CardTemplate template;
  final double
      aspectRatio; // 1.0 (Square), 9/16 (Story), 4/5 (Portrait), 16/9 (Landscape)
  final TextAlign textAlign;
  final double fontSize;
  final bool showWatermark;
  final CardStyle style;
  final CardFontFamily fontFamily;

  const CardCanvas({
    super.key,
    required this.repaintKey,
    required this.text,
    this.author,
    required this.template,
    required this.aspectRatio,
    required this.textAlign,
    required this.fontSize,
    required this.showWatermark,
    this.style = CardStyle.quote,
    this.fontFamily = CardFontFamily.modernSans,
  });

  TextStyle _getTextStyle({
    required double size,
    required FontWeight weight,
    required Color color,
    double height = 1.35,
    double? letterSpacing,
  }) {
    switch (fontFamily) {
      case CardFontFamily.modernSans:
        return TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing ?? -0.45,
        );
      case CardFontFamily.editorialSerif:
        return TextStyle(
          fontFamily: 'Playfair Display',
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing,
        );
      case CardFontFamily.boldImpact:
        return TextStyle(
          fontFamily: 'Anton',
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing ?? 0.5,
        );
      case CardFontFamily.techMono:
        return TextStyle(
          fontFamily: 'Space Mono',
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing,
        );
      case CardFontFamily.cleanOutfit:
        return TextStyle(
          fontFamily: 'Outfit',
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing ?? -0.2,
        );
      case CardFontFamily.spaceGrotesk:
        return TextStyle(
          fontFamily: 'Space Grotesk',
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing ?? -0.35,
        );
    }
  }

  Color get _badgeSurface => template.isDark
      ? Colors.white.withValues(alpha: 0.12)
      : Colors.white.withValues(alpha: 0.92);

  Color get _pillSurface =>
      template.isDark ? Colors.white : const Color(0xFF111214);

  Color get _pillText =>
      template.isDark ? const Color(0xFF111214) : Colors.white;

  Color get _innerWell => template.isDark
      ? Colors.white.withValues(alpha: 0.06)
      : Colors.white.withValues(alpha: 0.72);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final safeRatio = aspectRatio.clamp(0.4, 2.5);
    final logicalSize = Size(360, 360 / safeRatio);
    return Center(
      child: AspectRatio(
        aspectRatio: safeRatio,
        child: RepaintBoundary(
          key: repaintKey,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: logicalSize.width,
              height: logicalSize.height,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cardPadding =
                      (constraints.maxWidth * 0.065).clamp(16.0, 28.0);
                  return AnimatedContainer(
                    duration: reduceMotion ? Duration.zero : AppDurations.normal,
                    curve: Curves.easeOutCubic,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: template.backgroundGradient,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: template.isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : template.accentColor.withValues(alpha: 0.18),
                        width: 1,
                      ),
                    ),
                    child: CustomPaint(
                      painter: _CardDotPainter(
                        color: template.isDark
                            ? Colors.white.withValues(alpha: 0.055)
                            : template.accentColor.withValues(alpha: 0.10),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(cardPadding),
                        child: AnimatedSwitcher(
                          duration:
                              reduceMotion ? Duration.zero : AppDurations.fast,
                          child: KeyedSubtree(
                            key: ValueKey<CardStyle>(style),
                            child: _buildLayout(constraints),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BoxConstraints constraints) {
    switch (style) {
      case CardStyle.quote:
        return _buildQuoteLayout(constraints);
      case CardStyle.socialPost:
        return _buildSocialPostLayout(constraints);
      case CardStyle.memeImpact:
        return _buildMemeImpactLayout(constraints);
      case CardStyle.minimalNote:
        return _buildMinimalNoteLayout(constraints);
    }
  }

  // 1. Soft Pastel Quote Card with circular white quote badge & pill header
  Widget _buildQuoteLayout(BoxConstraints constraints) {
    final displayText =
        text.isEmpty ? 'Type your thought, quote or meme text here...' : text;
    final cleanAuthor =
        (author != null && author!.trim().isNotEmpty) ? author!.trim() : null;

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Top row: crisp circular quote badge + capsule tag
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _badgeSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.format_quote_rounded,
                size: 21,
                color: template.accentColor,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: _pillSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 11, color: _pillText),
                  const SizedBox(width: 4),
                  Text(
                    'Quote',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _pillText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // Center inner soft rounded well with quote typography
        Expanded(
          child: Center(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 12),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Text(
                    displayText,
                    textAlign: textAlign,
                    style: _getTextStyle(
                      size: fontSize + 2,
                      weight: FontWeight.w700,
                      color: template.textColor,
                      height: 1.38,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // Bottom author pill + clean watermark
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (cleanAuthor != null)
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _badgeSurface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '— $cleanAuthor',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: template.textColor.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              )
            else
              const SizedBox.shrink(),
            if (showWatermark) _buildWatermarkBadge(),
          ],
        ),
      ],
    );
  }

  // 2. Social Media Post Card with circular white avatar + rounded inner card
  Widget _buildSocialPostLayout(BoxConstraints constraints) {
    final displayText = text.isEmpty
        ? 'Drop your hot take, relatable tweet, or viral moment here...'
        : text;
    final authorClean = (author != null && author!.trim().isNotEmpty)
        ? author!.trim()
        : 'replyvibe';
    final displayAuthor = authorClean.replaceFirst(RegExp(r'^@+'), '').trim();
    final initial = displayAuthor.isNotEmpty
        ? displayAuthor.characters.first.toUpperCase()
        : 'R';
    final handle = (displayAuthor.isNotEmpty ? displayAuthor : 'replyvibe')
        .replaceAll(' ', '')
        .toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _badgeSurface,
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  color: template.accentColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayAuthor,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: template.textColor,
                    ),
                  ),
                  Text(
                    '@$handle',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11,
                      color: template.textColor.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _pillSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Now',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _pillText,
                ),
              ),
            ),
          ],
        ),
        Expanded(
          child: Center(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _innerWell,
                borderRadius: BorderRadius.circular(22),
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Align(
                  alignment: textAlign == TextAlign.center
                      ? Alignment.center
                      : (textAlign == TextAlign.right
                          ? Alignment.centerRight
                          : Alignment.centerLeft),
                  child: Text(
                    displayText,
                    textAlign: textAlign,
                    style: _getTextStyle(
                      size: fontSize,
                      weight: FontWeight.w600,
                      color: template.textColor,
                      height: 1.42,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showWatermark) Center(child: _buildWatermarkBadge()),
      ],
    );
  }

  // 3. Modern Bold Meme Card with black pill header
  Widget _buildMemeImpactLayout(BoxConstraints constraints) {
    final displayText =
        text.isEmpty ? 'PUNCHLINE OR RELATABLE MEME TEXT' : text.toUpperCase();
    final setup = author?.trim().isNotEmpty == true
        ? author!.trim().toUpperCase()
        : 'POV: JUST ONE MORE DRAFT';

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: _pillSurface,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              setup,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: _pillText,
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  displayText,
                  textAlign: textAlign,
                  style: _getTextStyle(
                    size: (fontSize + 2).clamp(16.0, 36.0),
                    weight: FontWeight.w800,
                    color: template.textColor,
                    letterSpacing: 0.5,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showWatermark) _buildWatermarkBadge(),
      ],
    );
  }

  // 4. Minimalist Pastel Memo Card
  Widget _buildMinimalNoteLayout(BoxConstraints constraints) {
    final displayText = text.isEmpty
        ? 'Write your stream of consciousness or midnight epiphany...'
        : text;
    final authorClean = (author != null && author!.trim().isNotEmpty)
        ? author!.trim()
        : 'Daily Memo';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: _badgeSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.push_pin_rounded,
                      size: 13, color: template.accentColor),
                  const SizedBox(width: 5),
                  Text(
                    'Memo',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: template.textColor,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: Text(
                authorClean,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: template.textColor.withValues(alpha: 0.6),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _innerWell,
              borderRadius: BorderRadius.circular(22),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Text(
                displayText,
                textAlign: textAlign,
                style: _getTextStyle(
                  size: fontSize,
                  weight: FontWeight.w500,
                  color: template.textColor,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ),
        if (showWatermark) ...[
          const SizedBox(height: 10),
          Center(child: _buildWatermarkBadge()),
        ],
      ],
    );
  }

  Widget _buildWatermarkBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: _badgeSurface.withValues(alpha: template.isDark ? 0.08 : 0.75),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 10,
            color: template.textColor.withValues(alpha: 0.55),
          ),
          const SizedBox(width: 4),
          Text(
            'Made with ReplyVibe AI',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: template.textColor.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardDotPainter extends CustomPainter {
  _CardDotPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 18.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (double y = spacing / 2; y < size.height; y += spacing) {
      for (double x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 0.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CardDotPainter oldDelegate) =>
      oldDelegate.color != color;
}
