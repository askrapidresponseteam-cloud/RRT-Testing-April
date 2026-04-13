import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import 'terms_and_conditions_screen.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // ── Consistent header ─────────────────────────────────────
            RrtHeader(),

            // ── Body ──────────────────────────────────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppConstants.screenMargins,
                  28,
                  AppConstants.screenMargins,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Eyebrow
                    const Text(
                      'EMERGENCY ANIMAL NETWORK',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 2.2,
                        color: AppTheme.neutralGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Headline
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.primaryBlack,
                          height: 1.15,
                          letterSpacing: -0.5,
                        ),
                        children: [
                          TextSpan(text: 'When seconds\nmatter,\n'),
                          TextSpan(
                            text: 'help arrives.',
                            style: TextStyle(
                              color: AppTheme.neutralGrey,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 36),

                    // Feature lines
                    _FeatureLine(
                      title: 'One tap SOS',
                      subtitle: 'Alert every volunteer in your district instantly',
                    ),
                    const SizedBox(height: 16),
                    _FeatureLine(
                      title: 'Photo + voice from scene',
                      subtitle: 'Help responders understand before they arrive',
                    ),
                    const SizedBox(height: 16),
                    _FeatureLine(
                      title: 'Coordinate in real time',
                      subtitle: 'Chat with the person who raised the alert',
                    ),

                    const Spacer(),
                  ],
                ),
              ),
            ),

            // ── Bottom button ─────────────────────────────────────────
            RrtBottomBar(
              label: 'GET STARTED',
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => const TermsAndConditionsScreen(),
                ),
              ),
              showDots: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureLine extends StatelessWidget {
  final String title;
  final String subtitle;
  const _FeatureLine({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 1,
          height: 38,
          color: Colors.grey.shade300,
          margin: const EdgeInsets.only(top: 3, right: 14),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.primaryBlack,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.neutralGrey,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared widgets used across all 3 onboarding screens
// ─────────────────────────────────────────────────────────────────────────────

/// Consistent header — same on every onboarding screen
class RrtHeader extends StatelessWidget {
  final String? stepLabel; // e.g. "2 of 3"
  const RrtHeader({this.stepLabel});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.screenMargins,
        vertical: 14,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.backgroundColor,
        border: Border(
          bottom: BorderSide(color: Color(0xFFEEEEEE), width: 0.5),
        ),
      ),
      child: Row(
        children: [
          // Paw icon in square border
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              border: Border.all(color: AppTheme.primaryBlack, width: 1),
            ),
            child: const Icon(
              Icons.pets,
              size: 16,
              color: AppTheme.primaryBlack,
            ),
          ),
          const SizedBox(width: 10),
          // Wordmark
          RichText(
            text: const TextSpan(
              children: [
                TextSpan(
                  text: 'Rapid',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.primaryBlack,
                  ),
                ),
                TextSpan(
                  text: ' Response Team',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.neutralGrey,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          if (stepLabel != null)
            Text(
              stepLabel!,
              style: const TextStyle(
                fontSize: 10,
                color: AppTheme.neutralGrey,
                letterSpacing: 0.8,
              ),
            ),
        ],
      ),
    );
  }
}

/// Bottom bar with black CTA button + optional progress dots
class RrtBottomBar extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool showDots;
  final int currentDot; // 0-indexed

  const RrtBottomBar({
    required this.label,
    required this.onTap,
    this.showDots = true,
    this.currentDot = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.screenMargins,
        12,
        AppConstants.screenMargins,
        24,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.backgroundColor,
        border: Border(
          top: BorderSide(color: Color(0xFFEEEEEE), width: 0.5),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: Material(
              color: onTap != null
                  ? AppTheme.primaryBlack
                  : AppTheme.primaryBlack.withValues(alpha: 0.4),
              child: InkWell(
                onTap: onTap,
                child: Center(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (showDots) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (i) {
                final active = i == currentDot;
                return Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: active
                        ? AppTheme.primaryBlack
                        : Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }
}
