import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';

class RrtLogo extends StatelessWidget {
  final double size;
  final double iconSize;
  final double borderWidth;
  final double borderRadius;
  final Color borderColor;
  final Color iconColor;
  final IconData icon;
  final bool showBorder;

  const RrtLogo({
    super.key,
    this.size = 48,
    this.iconSize = 24,
    this.borderWidth = 1,
    this.borderRadius = 0,
    this.borderColor = AppTheme.primaryBlack,
    this.iconColor = AppTheme.primaryBlack,
    this.icon = Icons.pets,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!showBorder) {
      return SizedBox(
        width: size,
        height: size,
        child: Icon(
          icon,
          size: iconSize,
          color: iconColor,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: Border.all(color: borderColor, width: borderWidth),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: iconColor,
      ),
    );
  }
}

class RrtWordmark extends StatelessWidget {
  final String title;
  final String subtitle;
  final double titleSize;
  final double subtitleSize;
  final Color titleColor;
  final Color subtitleColor;
  final FontWeight titleWeight;
  final FontWeight subtitleWeight;
  final double height;
  final CrossAxisAlignment crossAxisAlignment;
  final TextAlign textAlign;

  const RrtWordmark({
    super.key,
    this.title = AppConstants.brandTitle,
    this.subtitle = AppConstants.brandSubtitle,
    this.titleSize = 32,
    this.subtitleSize = 32,
    this.titleColor = AppTheme.primaryBlack,
    this.subtitleColor = AppTheme.neutralGrey,
    this.titleWeight = FontWeight.bold,
    this.subtitleWeight = FontWeight.bold,
    this.height = 1.1,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.textAlign = TextAlign.left,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Text(
          title,
          textAlign: textAlign,
          style: GoogleFonts.inter(
            fontSize: titleSize,
            fontWeight: titleWeight,
            color: titleColor,
            height: height,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: textAlign,
          style: GoogleFonts.inter(
            fontSize: subtitleSize,
            fontWeight: subtitleWeight,
            color: subtitleColor,
            height: height,
          ),
        ),
      ],
    );
  }
}

class RrtHeaderBranding extends StatelessWidget {
  final CrossAxisAlignment alignment;

  const RrtHeaderBranding({
    super.key,
    this.alignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    const double logoSize = 38;
    const double fontSize = 22;

    return Row(
      mainAxisAlignment: alignment == CrossAxisAlignment.center
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        const RrtLogo(size: logoSize, iconSize: 20),
        const SizedBox(width: 10),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: AppConstants.brandTitle,
                style: GoogleFonts.inter(
                  fontSize: fontSize,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryBlack,
                  height: 1.0,
                ),
              ),
              TextSpan(
                text: ' ${AppConstants.brandSubtitle}',
                style: GoogleFonts.inter(
                  fontSize: fontSize,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.neutralGrey,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Combined branding widget with logo and wordmark side by side
class RrtBranding extends StatelessWidget {
  final double scale;
  final bool showBorder;
  final double spacing;
  final CrossAxisAlignment alignment;

  const RrtBranding({
    super.key,
    this.scale = 1.0,
    this.showBorder = true,
    this.spacing = 16,
    this.alignment = CrossAxisAlignment.center,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Logo
        RrtLogo(
          size: 80 * scale,
          iconSize: showBorder ? 40 * scale : 80 * scale,
          borderWidth: showBorder ? 2 : 0,
          borderRadius: 0,
          showBorder: showBorder,
        ),
        SizedBox(width: spacing * scale),

        // Wordmark — font sized to match the logo height
        RrtWordmark(
          titleSize: 28 * scale,
          subtitleSize: 28 * scale,
          crossAxisAlignment: CrossAxisAlignment.start,
          textAlign: TextAlign.left,
        ),
      ],
    );
  }
}
