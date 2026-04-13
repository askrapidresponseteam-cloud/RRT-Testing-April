import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import '../core/services/profile_service.dart';
import 'profile_create_screen.dart';
import 'onboarding_screen.dart'
    ; // reuse shared widgets

class TermsAndConditionsScreen extends StatefulWidget {
  const TermsAndConditionsScreen({super.key});

  @override
  State<TermsAndConditionsScreen> createState() =>
      _TermsAndConditionsScreenState();
}

class _TermsAndConditionsScreenState
    extends State<TermsAndConditionsScreen> {
  bool _consentChecked = false;

  Future<void> _acceptTerms() async {
    await ProfileService.setTermsAccepted(true);
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ProfileCreateScreen()),
      );
    }
  }

  Future<void> _launchPrivacyPolicy() async {
    final url = Uri.parse(
        'https://askrapidresponseteam-cloud.github.io/rrt-privacy-policy');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ────────────────────────────────────────────────
            RrtHeader(stepLabel: '2 of 3'),

            // ── Title ─────────────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppConstants.screenMargins, 16,
                AppConstants.screenMargins, 14,
              ),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFEEEEEE), width: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Terms & Conditions',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.primaryBlack,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Please read before continuing.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.neutralGrey,
                    ),
                  ),
                ],
              ),
            ),

            // ── Scrollable content ────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppConstants.screenMargins, 16,
                  AppConstants.screenMargins, 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Critical warning
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'IMPORTANT NOTICE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.red.shade900,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'This app connects you with community volunteers only. '
                            'It does NOT connect to police, ambulance, or emergency '
                            'services. For life-threatening emergencies, call 112.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red.shade900,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    _introText(
                      'By using the Rapid Response Team (RRT) app, you agree to '
                      'these Terms. If you do not agree, please do not use the app.',
                    ),

                    const SizedBox(height: 14),
                    _section('1. Description of Service',
                        'RRT is a community-based emergency alert app that sends SOS alerts to nearby users within the same district. It provides technology-only alerting, does not provide emergency or rescue services, and is free and non-commercial.'),

                    _section('2. Eligibility',
                        'You must be 18 or older, provide your own valid mobile number, consent to location access, and agree not to impersonate any person or use another individual\'s phone number.'),

                    _section('3. User Data & Permissions',
                        'The app collects your name, mobile number, and location (district only). Data is used solely for app functionality and is not sold or shared for advertising.'),

                    // Privacy Policy link
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: GestureDetector(
                        onTap: _launchPrivacyPolicy,
                        child: const Text(
                          '📄 Read our Privacy Policy',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.accentRed,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),

                    _section('4. Location-Based Alerts',
                        'Location access is required to determine your district. SOS alerts are sent only to users in the same district. Disabling location may limit or prevent app functionality.'),

                    _section('5. SOS Usage Rules',
                        'Use SOS only for genuine animal welfare emergencies including threat to life, accidents, animal injury, or situations requiring immediate community assistance.\n\nProhibited: false/prank alerts, harassment, political or promotional activity, unlawful activity. Misuse may result in device blocking.'),

                    _section('6. Volunteer-Based Response',
                        'All users act as volunteers. Responding is voluntary. RRT does not guarantee response, timing, or outcome. Users must act responsibly and prioritise personal safety.'),

                    _section('7. No Emergency Service Guarantee',
                        'RRT does not replace police, ambulance, fire, or government authorities. Contact official emergency services when required.'),

                    _section('8. Content & Misuse',
                        'Photos and voice recordings must be lawful, accurate, and relevant to the emergency. Graphic, misleading, or abusive content is prohibited. RRT reserves the right to remove content and restrict access.'),

                    _section('9. Suspension & Termination',
                        'RRT may suspend or terminate access without notice for Terms violations, misuse, or legal/safety risks.'),

                    _section('10. Limitation of Liability',
                        'To the maximum extent permitted by law, RRT is not liable for injuries, losses, damages, delays, or failures arising from use of the app. Use is at your own risk.'),

                    _section('11. Changes & Governing Law',
                        'These Terms may be updated periodically. Continued use indicates acceptance. Governed by the laws of India. Indian courts have exclusive jurisdiction.'),

                    const Text(
                      'Last Updated: 22/01/2026',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.neutralGrey,
                        fontStyle: FontStyle.italic,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Consent checkbox
                    GestureDetector(
                      onTap: () =>
                          setState(() => _consentChecked = !_consentChecked),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: _consentChecked
                                    ? AppTheme.primaryBlack
                                    : Colors.transparent,
                                border: Border.all(
                                  color: AppTheme.primaryBlack,
                                  width: 1.5,
                                ),
                              ),
                              child: _consentChecked
                                  ? const Icon(
                                      Icons.check,
                                      size: 12,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'I understand and agree that my phone number will '
                                'be visible to community volunteers when I activate '
                                'an emergency alert.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.primaryBlack,
                                  height: 1.55,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),

            // ── Bottom button ─────────────────────────────────────────
            RrtBottomBar(
              label: 'ACCEPT & CONTINUE',
              onTap: _consentChecked ? _acceptTerms : null,
              showDots: true,
              currentDot: 1,
            ),
          ],
        ),
      ),
    );
  }

  Widget _introText(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: AppTheme.primaryBlack,
          height: 1.6,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _section(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryBlack,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.neutralGrey,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
