import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import '../core/services/profile_service.dart';
import 'main_navigation_screen.dart';
import 'onboarding_screen.dart'
    ; // reuse shared widgets
import '../services/district_subscription_service.dart';

class ProfileCreateScreen extends StatefulWidget {
  const ProfileCreateScreen({super.key});

  @override
  State<ProfileCreateScreen> createState() => _ProfileCreateScreenState();
}

class _ProfileCreateScreenState extends State<ProfileCreateScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  bool _consentChecked = false;

  @override
  void initState() {
    super.initState();
    _mobileController.addListener(_onMobileChanged);
  }

  @override
  void dispose() {
    _mobileController.removeListener(_onMobileChanged);
    _nameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  void _onMobileChanged() {
    if (_mobileController.text.length == 10) {
      FocusScope.of(context).unfocus();
      HapticFeedback.lightImpact();
    }
    setState(() {}); // rebuild to update button state
  }

  bool get _canProceed =>
      _nameController.text.trim().isNotEmpty &&
      ProfileService.isValidIndianMobile(_mobileController.text.trim()) &&
      _consentChecked;

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final mobile = _mobileController.text.trim();

    if (name.isEmpty) {
      _snack('Please enter your name');
      return;
    }
    if (!ProfileService.isValidIndianMobile(mobile)) {
      _snack('Please enter a valid 10-digit mobile number');
      return;
    }

    try {
      await ProfileService.saveProfile(name: name, mobile: mobile);

      final districtService = DistrictSubscriptionService();
      final lastDistrict = await districtService.getLastSubscribedDistrict();
      if (lastDistrict != null && lastDistrict.isNotEmpty) {
        districtService.registerSubscribedUser(lastDistrict);
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        );
      }
    } catch (e) {
      _snack('Failed to save profile. Please try again.');
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppTheme.accentRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: Column(
            children: [
              // ── Header ──────────────────────────────────────────────
              RrtHeader(stepLabel: '3 of 3'),

              // ── Scrollable form ──────────────────────────────────────
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppConstants.screenMargins, 20,
                    AppConstants.screenMargins, 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      const Text(
                        'Who are you?',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.primaryBlack,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Volunteers in your district will see this when you send an SOS.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.neutralGrey,
                          height: 1.4,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Name field
                      _UnderlineField(
                        label: 'YOUR NAME',
                        controller: _nameController,
                        hint: 'Enter your name',
                        inputFormatters: [
                          FilteringTextInputFormatter.deny(RegExp(r'[0-9]')),
                        ],
                        textCapitalization: TextCapitalization.words,
                        onChanged: (_) => setState(() {}),
                        helperText: 'As you\'d like to be known in the network.',
                      ),

                      const SizedBox(height: 24),

                      // Mobile field
                      _UnderlineField(
                        label: 'MOBILE NUMBER',
                        controller: _mobileController,
                        hint: '10-digit number',
                        keyboardType: TextInputType.number,
                        maxLength: 10,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        helperText: '10-digit Indian mobile number.',
                      ),

                      const SizedBox(height: 28),

                      // Consent checkbox
                      GestureDetector(
                        onTap: () => setState(
                            () => _consentChecked = !_consentChecked),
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
                                  'I understand my phone number will be visible '
                                  'to volunteers when I activate an SOS alert.',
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

                      const SizedBox(height: 10),

                      // Info note
                      Container(
                        padding: const EdgeInsets.all(12),
                        color: const Color(0xFFF8F8F6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Icon(
                              Icons.info_outline,
                              size: 14,
                              color: AppTheme.neutralGrey,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Your number is hidden the moment you stop the alert. '
                                'It\'s never stored publicly.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.neutralGrey,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Bottom button ────────────────────────────────────────
              RrtBottomBar(
                label: 'SAVE & ENTER THE NETWORK',
                onTap: _canProceed ? _saveProfile : null,
                showDots: true,
                currentDot: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Underline-style input field matching the approved design
class _UnderlineField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final String? helperText;

  const _UnderlineField({
    required this.label,
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.maxLength,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.helperText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 2.0,
            color: AppTheme.neutralGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          textCapitalization: textCapitalization,
          onChanged: onChanged,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w500,
            color: AppTheme.primaryBlack,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w400,
              color: AppTheme.neutralGrey,
            ),
            counterText: '',
            border: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.primaryBlack, width: 1.5),
            ),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.primaryBlack, width: 1.5),
            ),
            enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.primaryBlack, width: 1.5),
            ),
            contentPadding: const EdgeInsets.only(bottom: 8),
            isDense: true,
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 5),
          Text(
            helperText!,
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.neutralGrey,
            ),
          ),
        ],
      ],
    );
  }
}
