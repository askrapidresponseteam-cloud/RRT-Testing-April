import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';

/// Streams all conversations the current user participates in,
/// ordered by most recent message activity.
///
/// A conversation is shown only when ALL of these hold:
///   1. It has at least one message (prevents ghost chats)
///   2. The SOS alert it belongs to is still active
///   3. The conversation's [chat_sos_session_id] matches the current
///      [active_session_id] on the alert — this ensures that if the same
///      person raises a new SOS, the old chat from a previous SOS is hidden
///      automatically without any cleanup needed.
final conversationsProvider =
    StreamProvider.autoDispose<List<Map<String, dynamic>>>((ref) async* {
  String fid;
  try {
    fid = await FirebaseInstallations.instance.getId();
  } catch (e) {
    debugPrint('conversationsProvider: failed to get FID: $e');
    yield [];
    return;
  }

  await for (final snap in FirebaseFirestore.instance
      .collection('sos_conversations')
      .where('participants', arrayContains: fid)
      .orderBy('last_message_at', descending: true)
      .snapshots()) {

    final conversations = <Map<String, dynamic>>[];

    for (final doc in snap.docs) {
      final data = <String, dynamic>{'conv_id': doc.id, ...doc.data()};

      // Gate 1: must have at least one message
      final messages = data['messages'] as List<dynamic>? ?? [];
      if (messages.isEmpty) continue;

      // Gate 2 + 3: alert must be active AND session IDs must match
      final ownerFid = data['active_alert_owner'] as String?;
      final convSessionId = data['chat_sos_session_id'] as String?;

      if (ownerFid == null || ownerFid.isEmpty ||
          convSessionId == null || convSessionId.isEmpty) {
        // Missing session info — hide to be safe
        continue;
      }

      try {
        final alertDoc = await FirebaseFirestore.instance
            .collection('sos_alerts')
            .doc(ownerFid)
            .get();

        if (!alertDoc.exists) continue;

        final alertData = alertDoc.data()!;
        final isActive = alertData['active'] == true;
        final currentSessionId = alertData['active_session_id'] as String?;

        // Only show if the alert is active AND this chat belongs to the
        // current SOS session — not a previous one
        if (!isActive || currentSessionId != convSessionId) continue;

        conversations.add(data);
      } catch (e) {
        debugPrint('conversationsProvider: alert check failed for $ownerFid: $e');
        // Skip on error — safer to hide than show a stale chat
      }
    }

    yield conversations;
  }
});

/// Streams a single conversation document by ID.
final conversationDocProvider =
    StreamProvider.autoDispose.family<Map<String, dynamic>?, String>(
        (ref, convId) {
  return FirebaseFirestore.instance
      .collection('sos_conversations')
      .doc(convId)
      .snapshots()
      .map((doc) {
    if (!doc.exists) return null;
    return <String, dynamic>{'conv_id': doc.id, ...doc.data()!};
  });
});

/// Streams whether a specific chat session is currently active.
///
/// Active means both conditions hold:
///   1. The SOS alert is active (`sos_alerts/{ownerFid}.active == true`)
///   2. The alert's current session ID matches the token stored when the chat
///      was last initiated (`active_session_id == chatSosSessionId`)
///
/// Condition 2 means a re-triggered SOS automatically "archives" the chat
/// without any expiry path needing to touch sos_conversations — the two
/// session IDs simply diverge until the responder taps CHAT again.
///
/// The parameter is a Dart record `(ownerFid, chatSosSessionId)`.
final chatSessionActiveProvider =
    StreamProvider.autoDispose.family<bool, (String, String)>(
        (ref, params) {
  final (ownerFid, chatSosSessionId) = params;
  if (ownerFid.isEmpty || chatSosSessionId.isEmpty) return Stream.value(false);
  return FirebaseFirestore.instance
      .collection('sos_alerts')
      .doc(ownerFid)
      .snapshots()
      .map((doc) {
    if (!doc.exists) return false;
    final data = doc.data()!;
    return data['active'] == true &&
        data['active_session_id'] == chatSosSessionId;
  });
});
