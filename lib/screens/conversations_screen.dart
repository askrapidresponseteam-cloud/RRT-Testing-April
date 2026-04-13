import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import '../core/providers/chat_provider.dart';
import '../core/providers/district_provider.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import 'chat_screen.dart';

/// Shows all 1:1 emergency conversations the current user is part of.
/// Streams from sos_conversations where participants arrayContains currentFid.
class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String? _currentFid;
  int _subscriberCount = 0;
  String _districtState = '';
  String _district = '';

  @override
  void initState() {
    super.initState();
    _loadFid();
  }

  Future<void> _loadFid() async {
    try {
      final fid = await FirebaseInstallations.instance.getId();
      if (mounted) setState(() => _currentFid = fid);
    } catch (e) {
      debugPrint('ConversationsScreen: failed to load FID: $e');
    }
  }

  Future<void> _fetchDistrictInfo(String district) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('subscribed_users')
          .where('district', isEqualTo: district)
          .get();
      final count = snap.docs.length;
      final state = snap.docs.isNotEmpty
          ? (snap.docs.first.data()['state'] as String? ?? '')
          : '';
      if (mounted) {
        setState(() {
          _district = district;
          _subscriberCount = count;
          _districtState = state;
        });
      }
    } catch (e) {
      debugPrint('ConversationsScreen: district info fetch failed: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _loadSubscribers() async {
    if (_district.isEmpty) return [];
    final snap = await FirebaseFirestore.instance
        .collection('subscribed_users')
        .where('district', isEqualTo: _district)
        .get();
    final users = snap.docs.map((d) => d.data()).toList();
    // Sync banner count with the same snapshot powering the list
    if (mounted) setState(() => _subscriberCount = users.length);
    return users;
  }

  void _showSubscribersSheet() {
    if (_subscriberCount == 0) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,

      builder: (_) => _SubscribersSheet(
        district: _district,
        districtLabel: _titleCase(_district.replaceAll('_', ' ')),
        loadSubscribers: _loadSubscribers,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final conversationsAsync = ref.watch(conversationsProvider);
    final districtAsync = ref.watch(currentDistrictProvider);

    // Fetch subscriber info whenever the district changes
    districtAsync.whenData((district) {
      if (district != null && district.isNotEmpty && district != _district) {
        _fetchDistrictInfo(district);
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDistrictBanner(districtAsync),
        _buildSectionHeader(conversationsAsync),
        Expanded(
          child: conversationsAsync.when(
            data: (conversations) {
              if (conversations.isEmpty) return _buildEmptyState();
              return ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.screenMargins,
                  vertical: 8,
                ),
                itemCount: conversations.length,
                itemBuilder: (context, index) =>
                    _buildConversationTile(conversations[index]),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Unable to load conversations. Please check your connection.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _titleCase(String s) => s
      .split(' ')
      .map((w) => w.isNotEmpty ? w[0].toUpperCase() + w.substring(1) : w)
      .join(' ');

  Widget _buildDistrictBanner(AsyncValue<String?> districtAsync) {
    final district = districtAsync.valueOrNull ?? '';
    if (district.isEmpty) return const SizedBox.shrink();

    final districtFormatted = _titleCase(district.replaceAll('_', ' '));
    final stateFormatted = _districtState.isNotEmpty
        ? _titleCase(_districtState.replaceAll('_', ' '))
        : '';
    final location = stateFormatted.isNotEmpty
        ? '$districtFormatted, $stateFormatted'
        : districtFormatted;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.screenMargins,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            location,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryBlack,
            ),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: _subscriberCount > 0 ? _showSubscribersSheet : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _subscriberCount > 0
                      ? '$_subscriberCount ${_subscriberCount == 1 ? 'person' : 'people'} subscribed in this area'
                      : 'Loading area info...',
                  style: TextStyle(
                    fontSize: 12,
                    color: _subscriberCount > 0
                        ? AppTheme.primaryBlack
                        : AppTheme.textSecondary,
                    height: 1.4,
                    decoration: _subscriberCount > 0
                        ? TextDecoration.underline
                        : TextDecoration.none,
                  ),
                ),
                if (_subscriberCount > 0) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right,
                      size: 14, color: AppTheme.primaryBlack),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(AsyncValue<List<Map<String, dynamic>>> async) {
    final count = async.valueOrNull?.length ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.screenMargins,
        16,
        AppConstants.screenMargins,
        12,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'EMERGENCY CHATS',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: AppTheme.textSecondary,
            ),
          ),
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              color: AppTheme.primaryBlack,
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.screenMargins,
          vertical: 32,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.forum_outlined, size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 20),
            const Text(
              'No conversations yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'This is not a general chat app.\n\n'
              'These conversations exist solely to coordinate emergency '
              'response. When you tap CHAT on an active SOS alert, '
              'your direct channel with that person appears here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade500,
                height: 1.7,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConversationTile(Map<String, dynamic> conv) {
    final convId = conv['conv_id'] as String? ?? '';
    final participantNames =
        (conv['participant_names'] as Map<String, dynamic>? ?? {});
    final activeAlertOwner = conv['active_alert_owner'] as String? ?? '';
    final chatSosSessionId = conv['chat_sos_session_id'] as String? ?? '';
    final district = conv['alert_district'] as String? ?? '';
    final rawMessages = conv['messages'] as List<dynamic>? ?? [];
    final messages = rawMessages.cast<Map<String, dynamic>>();

    final otherFid = _otherFid(conv);
    final otherName =
        participantNames[otherFid] as String? ?? 'Unknown';

    final lastMsg = messages.isNotEmpty ? messages.last : null;
    final lastText = lastMsg?['text'] as String? ?? '';
    final lastTs = lastMsg?['timestamp'] as int? ?? 0;
    final lastFromMe = lastMsg?['from'] == _currentFid;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            convId: convId,
            otherFid: otherFid,
            otherName: otherName,
            district: district,
            shouldInitiate: false,
          ),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey.shade200),

        ),
        child: Row(
          children: [
            // Avatar initial
            Container(
              width: 46,
              height: 46,
              color: AppTheme.primaryBlack,
              child: Center(
                child: Text(
                  otherName.isNotEmpty
                      ? otherName[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          otherName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryBlack,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (lastTs > 0)
                        Text(
                          _formatTime(lastTs),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.neutralGrey,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatDistrict(district),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.neutralGrey,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (lastText.isNotEmpty)
                    Text(
                      lastFromMe ? 'You: $lastText' : lastText,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    )
                  else
                    Text(
                      'No messages yet',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade400,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: 10),
            // Live active/archived indicator — streams sos_alerts
            _StatusDot(
              ownerFid: activeAlertOwner,
              chatSosSessionId: chatSosSessionId,
            ),
          ],
        ),
      ),
    );
  }

  /// Returns the FID of the participant who is NOT the current user.
  String _otherFid(Map<String, dynamic> conv) {
    if (_currentFid == null) return '';
    final list =
        (conv['participants'] as List<dynamic>? ?? []).cast<String>();
    return list.firstWhere((p) => p != _currentFid, orElse: () => '');
  }

  String _formatDistrict(String d) =>
      d.replaceAll('_', ' ').toUpperCase();

  String _formatTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${dt.day}/${dt.month}';
  }
}

/// Bottom sheet that lazily fetches and displays the list of subscribed users
/// for a given district.
class _SubscribersSheet extends StatefulWidget {
  final String district;
  final String districtLabel;
  final Future<List<Map<String, dynamic>>> Function() loadSubscribers;

  const _SubscribersSheet({
    required this.district,
    required this.districtLabel,
    required this.loadSubscribers,
  });

  @override
  State<_SubscribersSheet> createState() => _SubscribersSheetState();
}

class _SubscribersSheetState extends State<_SubscribersSheet> {
  late final Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loadSubscribers();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.7;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Responders in ${widget.districtLabel}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryBlack,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'People subscribed to alerts in this area.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
          ),
          Divider(height: 24, color: Colors.grey.shade200),
          Flexible(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError || !snap.hasData || snap.data!.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'No subscribers found.',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  );
                }
                final users = snap.data!;
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  shrinkWrap: true,
                  itemCount: users.length,
                  separatorBuilder: (context, _) =>
                      Divider(height: 1, color: Colors.grey.shade100),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final name = user['name'] as String? ?? 'Unknown';
                    final initial =
                        name.isNotEmpty ? name[0].toUpperCase() : '?';
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      leading: Container(
                        width: 40, height: 40,
                        color: AppTheme.primaryBlack,
                        child: Center(child: Text(
                          initial,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        )),
                      ),
                      title: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.primaryBlack,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Isolated widget so only the dot re-renders on alert/session status changes.
class _StatusDot extends ConsumerWidget {
  final String ownerFid;
  final String chatSosSessionId;
  const _StatusDot({
    required this.ownerFid,
    required this.chatSosSessionId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActive = (ownerFid.isEmpty || chatSosSessionId.isEmpty)
        ? false
        : ref
                .watch(chatSessionActiveProvider((ownerFid, chatSosSessionId)))
                .valueOrNull ??
            false;

    return Tooltip(
      message: isActive ? 'SOS active' : 'SOS inactive',
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: isActive ? Colors.green : Colors.grey.shade300,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
