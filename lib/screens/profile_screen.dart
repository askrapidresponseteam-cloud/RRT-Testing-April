import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import '../core/services/profile_service.dart';
import '../widgets/labeled_text_field.dart';
import '../widgets/rrt_primary_button.dart';
import 'onboarding_screen.dart';
import '../services/district_subscription_service.dart';

/// Profile screen showing user information
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  
  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }
  
  Future<void> _loadProfileData() async {
    final name = await ProfileService.getUserName();
    final mobile = await ProfileService.getUserMobile();
    
    if (mounted) {
      setState(() {
        _nameController.text = name ?? '';
        _mobileController.text = mobile ?? '';
      });
    }
  }
  
  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Return Scaffold with bottomNavigationBar for button positioning
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Column(
        children: [
          // Page Title
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Your Profile',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppTheme.primaryBlack,
              ),
            ),
          ),

          // Form Content (Scrollable)
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.screenMargins),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Name Field
              LabeledTextField(
                label: 'NAME',
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textStyle: const TextStyle(
                  fontSize: 18,
                  color: Colors.black,
                  fontWeight: FontWeight.w500,
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Mobile Number Field
              LabeledTextField(
                label: 'MOBILE NUMBER',
                controller: _mobileController,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                counterText: '',
                textStyle: const TextStyle(
                  fontSize: 18,
                  color: Colors.black,
                  fontWeight: FontWeight.w500,
                ),
              ),
              
              const SizedBox(height: AppConstants.brandBodySpacing),
              
              // Privacy Notice
              const Text(
                'MANDATORY FOR ALERTS.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'YOUR PHONE NUMBER IS EXPOSED ONLY WHEN AN SOS ALERT IS ACTIVE.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  height: 1.4,
                ),
              ),
              
              const SizedBox(height: 48),
              
              // Delete Data Section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning_amber, color: Colors.red.shade700, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          'DANGER ZONE',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.accentRed,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Delete all your data including profile, emergency contact info, and alert history. This action cannot be undone.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.primaryBlack,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _showDeleteConfirmationDialog,
                        icon: const Icon(Icons.delete_forever, size: 20),
                        label: const Text('DELETE MY DATA'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.accentRed,
                          side: BorderSide(color: Colors.red.shade700, width: 2),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.zero,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Privacy Policy Link
              Center(
                child: GestureDetector(
                  onTap: _launchPrivacyPolicy,
                  child: Text(
                    '📄 Privacy Policy',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.neutralGrey,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ),
        ],
        ),
      ),
      // Bottom button without footer badges
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(AppConstants.defaultPadding),
        decoration: const BoxDecoration(
          color: AppTheme.backgroundColor,
        ),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: Material(
            color: AppTheme.primaryBlack,
            child: InkWell(
              onTap: () async {
            final name = _nameController.text.trim();
            final mobile = _mobileController.text.trim();
            
            if (name.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please enter your name'),
                  backgroundColor: AppTheme.errorColor,
                ),
              );
              return;
            }
            
            if (mobile.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please enter your mobile number'),
                  backgroundColor: AppTheme.errorColor,
                ),
              );
              return;
            }
            
            if (!ProfileService.isValidIndianMobile(mobile)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please enter a valid 10-digit mobile number'),
                  backgroundColor: AppTheme.errorColor,
                ),
              );
              return;
            }
            
            try {
              await ProfileService.saveProfile(
                name: name,
                mobile: mobile,
              );

              // Re-register with subscribed_users so the collection reflects
              // the updated name/number for the current district.
              final districtService = DistrictSubscriptionService();
              final lastDistrict = await districtService.getLastSubscribedDistrict();
              if (lastDistrict != null && lastDistrict.isNotEmpty) {
                districtService.registerSubscribedUser(lastDistrict);
              }
              
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Profile updated successfully'),
                    backgroundColor: AppTheme.successColor,
                  ),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Failed to update profile. Please try again.'),
                    backgroundColor: AppTheme.errorColor,
                  ),
                );
              }
            }
          },
        ),
      ),
    );
  }

  /// Show confirmation dialog before deleting all data
  Future<void> _showDeleteConfirmationDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        title: Row(
          children: [
            Icon(Icons.warning_amber, color: Colors.red.shade700, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Delete All Data?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: const Text(
          'This will permanently delete:\n\n'
          '• Your profile (name and mobile number)\n'
          '• Emergency contact information\n'
          '• Alert history and preferences\n'
          '• All app data and settings\n\n'
          'This action cannot be undone. You will need to set up your profile again to use the app.',
          style: TextStyle(
            fontSize: 15,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentRed,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: const Text(
              'DELETE',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _deleteAllData();
    }
  }

  /// Delete all user data and navigate to onboarding
  Future<void> _deleteAllData() async {
    try {
      // Show loading indicator
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 16),
                Text('Deleting all data...'),
              ],
            ),
            duration: Duration(seconds: 2),
          ),
        );
      }

      // Delete Firestore documents (sos_alerts + subscribed_users)
      await ProfileService.deleteUserFirestoreData();

      // Delete all data from SharedPreferences
      await ProfileService.deleteAllData();

      // Wait a moment for the snackbar
      await Future.delayed(const Duration(milliseconds: 500));

      // Navigate to onboarding screen and remove all previous routes
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const OnboardingScreen()),
          (route) => false,
        );

        // Show success message after navigation
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✅ All data deleted successfully'),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 3),
              ),
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete data: $e'),
            backgroundColor: AppTheme.errorColor,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  /// Launch privacy policy in browser
  Future<void> _launchPrivacyPolicy() async {
    final url = Uri.parse('https://askrapidresponseteam-cloud.github.io/rrt-privacy-policy');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unable to open privacy policy. Please visit the URL manually.'),
              backgroundColor: AppTheme.errorColor,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to open privacy policy. Please check your internet connection.'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }
}