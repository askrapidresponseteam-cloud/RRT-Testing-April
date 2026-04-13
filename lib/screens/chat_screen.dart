import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_app_installations/firebase_app_installations.dart';
import '../core/config/api_config.dart';
import '../core/providers/chat_provider.dart';
import '../core/services/notification_service.dart';
import '../core/services/profile_service.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';

/// 1:1 chat screen between a volunteer and an SOS sender.
///
/// [convId]         – deterministic conversation document ID (sorted FIDs joined by '_')
/// [otherFid]       – FID of the other participant
/// [otherName]      – display name of the other participant
/// [district]       – district this conversation belongs to
/// [shouldInitiate] – true when navigating from an alert card (creates/upserts the doc)
class ChatScreen extends ConsumerStatefulWidget {
  final String convId;
  final String otherFid;
  final String otherName;
  final String district;
  final bool shouldInitiate;

  const ChatScreen({
    super.key,
    required this.convId,
    required this.otherFid,
    required this.otherName,
    required this.district,
    this.shouldInitiate = false,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String? _currentFid;
  bool _isSending = false;
  bool _isInitiating = false;
  bool _hasInitiated = false;
  String? _initError;

  @override
  void initState() {
    super.initState();
    // Tell NotificationService which conversation is active so foreground
    // chat notifications are suppressed while the user is here.
    NotificationService.setActiveChatConvId(widget.convId);
    _init();
  }

  @override
  void dispose() {
    NotificationService.setActiveChatConvId(null);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      _currentFid = await FirebaseInstallations.instance.getId();
    } catch (e) {
      debugPrint('ChatScreen: failed to get FID: $e');
    }
    // Conversation is only created when the first message is sent
    // (lazy initiation) — not on open. This prevents empty ghost chats.
  }

  Future<void> _initiateConversation() async {
    if (!mounted) return;
    setState(() {
      _isInitiating = true;
      _initError = null;
    });
    try {
      final myName = await ProfileService.getUserName() ?? 'Unknown';
      final response = await http
          .post(
            Uri.parse(ApiConfig.chatInitiateEndpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'responder_fid': _currentFid,
              'responder_name': myName,
              'sender_fid': widget.otherFid,
              'sender_name': widget.otherName,
              'district': widget.district,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _initError = 'Failed to start conversation. Please try again.';
          _isInitiating = false;
        });
      } else {
        setState(() => _isInitiating = false);
      }
    } catch (e) {
      debugPrint('ChatScreen: initiate failed: $e');
      if (mounted) {
        setState(() {
          _initError = 'Network error. Please check your connection.';
          _isInitiating = false;
        });
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _currentFid == null || _isSending) return;

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      // Lazily initiate conversation on first send if needed
      if (widget.shouldInitiate && !_hasInitiated) {
        final myName = await ProfileService.getUserName() ?? 'Unknown';
        final initResponse = await http
            .post(
              Uri.parse(ApiConfig.chatInitiateEndpoint),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'responder_fid': _currentFid,
                'responder_name': myName,
                'sender_fid': widget.otherFid,
                'sender_name': widget.otherName,
                'district': widget.district,
              }),
            )
            .timeout(const Duration(seconds: 15));
        if (initResponse.statusCode == 200) {
          _hasInitiated = true;
        } else {
          if (mounted) {
            _messageController.text = text;
            setState(() => _isSending = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Failed to start conversation. Please try again.'),
                backgroundColor: AppTheme.accentRed,
              ),
            );
          }
          return;
        }
      }
      final response = await http
          .post(
            Uri.parse(ApiConfig.chatSendMessageEndpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'conv_id': widget.convId,
              'from_fid': _currentFid,
              'text': text,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (response.statusCode != 200) {
        _messageController.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to send message. Please try again.'),
            backgroundColor: AppTheme.accentRed,
          ),
        );
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    } catch (e) {
      if (mounted) {
        _messageController.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Network error. Message not sent.'),
            backgroundColor: AppTheme.accentRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  String _formatTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${dt.day}/${dt.month}';
  }

  @override
  Widget build(BuildContext context) {
    final convAsync = ref.watch(conversationDocProvider(widget.convId));

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryBlack,
        foregroundColor: AppTheme.pureWhite,
        elevation: 0,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.otherName,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.pureWhite,
              ),
            ),
            Text(
              _titleCase(widget.district.replaceAll('_', ' ')),
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.neutralGrey,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
      body: _isInitiating
          ? const Center(child: CircularProgressIndicator())
          : _initError != null
              ? _buildErrorView()
              : convAsync.when(
                  data: (conv) => _buildChatBody(conv),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => _buildErrorView(
                      message: 'Unable to load conversation.'),
                ),
      ),
    );
  }

  Widget _buildErrorView({String? message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.screenMargins),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              message ?? _initError ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            if (widget.shouldInitiate) ...[
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  setState(() => _initError = null);
                  _initiateConversation();
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlack),
                child: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _titleCase(String s) => s
      .split(' ')
      .map((w) => w.isNotEmpty ? w[0].toUpperCase() + w.substring(1) : w)
      .join(' ');

  Widget _buildChatBody(Map<String, dynamic>? conv) {
    final activeAlertOwner =
        conv?['active_alert_owner'] as String? ?? widget.otherFid;
    final chatSosSessionId =
        conv?['chat_sos_session_id'] as String? ?? '';
    // Optimistically treat as active while loading so the input isn't
    // disabled before we know the real state.
    final isAlertActive = conv == null
        ? true
        : ref
                .watch(chatSessionActiveProvider(
                    (activeAlertOwner, chatSosSessionId)))
                .valueOrNull ??
            true;

    final rawMessages = conv?['messages'] as List<dynamic>? ?? [];
    final messages = rawMessages.cast<Map<String, dynamic>>();

    return Column(
      children: [
        if (!isAlertActive) _buildArchivedBanner(),
        Expanded(
          child: messages.isEmpty
              ? _buildEmptyState(isAlertActive)
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.screenMargins,
                    vertical: 16,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg['from'] == _currentFid;
                    return _buildMessageBubble(msg, isMe);
                  },
                ),
        ),
        if (isAlertActive) _buildInputBar(),
      ],
    );
  }

  Widget _buildArchivedBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      color: Colors.amber.shade50,
      child: Row(
        children: [
          Icon(Icons.archive_outlined, size: 16, color: Colors.amber.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'This conversation is archived. Chat resumes only after a new '
              'SOS is raised and a responder taps the Chat button on the alert.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.amber.shade900,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isAlertActive) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.screenMargins),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.chat_bubble_outline,
                size: 52, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text(
              'No messages yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isAlertActive
                  ? 'This is a direct emergency coordination channel. '
                      'Send a message to get in touch.'
                  : 'This conversation is archived.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.neutralGrey,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe) {
    final timestamp = msg['timestamp'] as int? ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) const SizedBox(width: 4),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMe ? AppTheme.primaryBlack : Colors.grey.shade100,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft:
                      isMe ? const Radius.circular(16) : Radius.zero,
                  bottomRight:
                      isMe ? Radius.zero : const Radius.circular(16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    msg['text'] as String? ?? '',
                    style: TextStyle(
                      fontSize: 14,
                      color: isMe
                          ? AppTheme.pureWhite
                          : AppTheme.primaryBlack,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatTime(timestamp),
                    style: TextStyle(
                      fontSize: 10,
                      color: isMe
                          ? Colors.grey.shade400
                          : AppTheme.neutralGrey,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isMe) const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 10,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              maxLines: 4,
              minLines: 1,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Type a message...',
                hintStyle: const TextStyle(color: AppTheme.neutralGrey),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: AppTheme.primaryBlack),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _isSending ? null : _sendMessage,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _isSending
                    ? Colors.grey.shade300
                    : AppTheme.primaryBlack,
                shape: BoxShape.circle,
              ),
              child: _isSending
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
