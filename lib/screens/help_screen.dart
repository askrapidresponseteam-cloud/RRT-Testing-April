import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../core/services/profile_service.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import 'how_to_use_screen.dart';

/// Help screen with app usage instructions and support options
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  bool _isContactExpanded = false;

  final _subjectController = TextEditingController();
  final _emailController = TextEditingController();
  final _messageController = TextEditingController();
  String _userName = '';
  bool _isSending = false;
  bool _sendSuccess = false;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    _loadUserName();
  }

  Future<void> _loadUserName() async {
    final name = await ProfileService.getUserName();
    if (mounted) {
      setState(() {
        _userName = name ?? '';
      });
    }
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitFeedback() async {
    final subject = _subjectController.text.trim();
    final email = _emailController.text.trim();
    final message = _messageController.text.trim();

    if (email.isEmpty) {
      setState(() => _sendError = 'Please enter your email.');
      return;
    }

    if (message.isEmpty) {
      setState(() => _sendError = 'Please enter a message.');
      return;
    }

    setState(() {
      _isSending = true;
      _sendError = null;
    });

    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/feedback'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': _userName.isNotEmpty ? _userName : 'Anonymous',
              'email': email,
              'subject': subject.isNotEmpty ? subject : 'General',
              'message': message,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        _subjectController.clear();
        _emailController.clear();
        _messageController.clear();
        setState(() {
          _sendSuccess = true;
          _isSending = false;
        });
      } else {
        setState(() {
          _sendError = 'Something went wrong. Please try again.';
          _isSending = false;
        });
      }
    } catch (_) {
      setState(() {
        _sendError = 'Could not connect. Check your internet and try again.';
        _isSending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppConstants.screenMargins),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),

            // How to Use Button
            _buildNavigationButton(
              title: 'How to Use',
              icon: Icons.info_outline,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const HowToUseScreen()),
                );
              },
            ),

            const SizedBox(height: 16),

            // Contact Us Expandable Section
            _buildContactUsSection(),

            const SizedBox(height: 16),

            // Report Issue Button (non-functional as requested)
            // _buildReportIssueButton(),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationButton({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(0),
        border: Border.all(color: Colors.grey.shade200, width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: AppTheme.primaryBlack,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.primaryBlack,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 18,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContactUsSection() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(0),
        border: Border.all(color: Colors.grey.shade200, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _isContactExpanded = !_isContactExpanded;
                if (!_isContactExpanded) {
                  _sendSuccess = false;
                  _sendError = null;
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    Icons.email_outlined,
                    size: 24,
                    color: AppTheme.primaryBlack,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Contact Us',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.primaryBlack,
                      ),
                    ),
                  ),
                  Icon(
                    _isContactExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 24,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_isContactExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: _sendSuccess
                  ? _buildSuccessState()
                  : _buildForm(),
            ),
        ],
      ),
    );
  }

  Widget _buildSuccessState() {
    return Column(
      children: [
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: AppTheme.successColor.withValues(alpha: 0.08),
            border: Border.all(
              color: AppTheme.successColor.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            children: [
              Icon(Icons.check_circle_outline,
                  color: AppTheme.successColor, size: 36),
              const SizedBox(height: 10),
              Text(
                'Message sent!',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.successColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "We'll get back to you from ask@rapid-response.in",
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => setState(() => _sendSuccess = false),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlack,
              foregroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero),
              padding: const EdgeInsets.symmetric(vertical: 14),
              elevation: 0,
            ),
            child: Text(
              'Send another message',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Have a question or feedback? Send us a message.',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppTheme.textSecondary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),

        // Name — read-only, pre-filled from profile
        TextField(
          readOnly: true,
          controller: TextEditingController(text: _userName),
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.primaryBlack),
          decoration: InputDecoration(
            labelText: 'Name',
            labelStyle:
                GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
            filled: true,
            fillColor: Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
            suffixIcon:
                Icon(Icons.lock_outline, size: 16, color: Colors.grey.shade400),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
        const SizedBox(height: 12),

        // Subject
        TextField(
          controller: _subjectController,
          textCapitalization: TextCapitalization.sentences,
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.primaryBlack),
          decoration: InputDecoration(
            labelText: 'Subject',
            labelStyle:
                GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: AppTheme.primaryBlack),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
        const SizedBox(height: 12),

        // Email
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.primaryBlack),
          decoration: InputDecoration(
            labelText: 'Your Email',
            labelStyle:
                GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: AppTheme.primaryBlack),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
        const SizedBox(height: 12),

        // Message
        TextField(
          controller: _messageController,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.primaryBlack),
          decoration: InputDecoration(
            labelText: 'Message',
            alignLabelWithHint: true,
            labelStyle:
                GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: AppTheme.primaryBlack),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),

        if (_sendError != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.error_outline, size: 16, color: AppTheme.errorColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _sendError!,
                  style: GoogleFonts.inter(
                      fontSize: 13, color: AppTheme.errorColor),
                ),
              ),
            ],
          ),
        ],

        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isSending ? null : _submitFeedback,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlack,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.grey.shade300,
              shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero),
              padding: const EdgeInsets.symmetric(vertical: 14),
              elevation: 0,
            ),
            child: _isSending
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Send Message',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
