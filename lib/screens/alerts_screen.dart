import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:just_audio/just_audio.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import '../core/providers/alerts_provider.dart';
import '../core/providers/location_provider.dart';
import 'chat_screen.dart';

/// Alerts screen showing nearby SOS situations
/// Watches activeAlertsProvider to display real-time emergency alerts
class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String? _currentFid;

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
      debugPrint('AlertsScreen: failed to load FID: $e');
    }
  }

  /// Get user's current position for distance calculations
  /// Returns Position object or null if unavailable
  Future<Position?> _getUserPosition(dynamic locationService) async {
    try {
      // Get current location from location service
      final locationData = await locationService.getCurrentLocation();
      
      if (locationData == null) {
        return null;
      }
      
      // Convert LocationData to Position for distance calculations
      return Position(
        latitude: locationData.latitude,
        longitude: locationData.longitude,
        timestamp: locationData.timestamp,
        accuracy: 0.0,
        altitude: 0.0,
        altitudeAccuracy: 0.0,
        heading: 0.0,
        headingAccuracy: 0.0,
        speed: 0.0,
        speedAccuracy: 0.0,
      );
    } catch (e) {
      debugPrint('Failed to get user position: $e');
      return null;
    }
  }
  
  /// Calculate distance between user and alert location
  /// Returns distance in kilometers, or null if calculation fails
  double? _calculateDistance(double? alertLat, double? alertLng, Position? userPosition) {
    if (alertLat == null || alertLng == null || userPosition == null) {
      return null;
    }
    
    try {
      // Use Geolocator's distance calculation (returns meters)
      final distanceInMeters = Geolocator.distanceBetween(
        userPosition.latitude,
        userPosition.longitude,
        alertLat,
        alertLng,
      );
      
      // Convert to kilometers and round to 1 decimal place
      return double.parse((distanceInMeters / 1000).toStringAsFixed(1));
    } catch (e) {
      return null;
    }
  }
  
  String _formatDistanceRange(double distance) {
    // Calculate range by adding 10 km buffer
    final lowerBound = distance.round();
    final upperBound = (distance + 8).round();
    
    return 'Approx $lowerBound–$upperBound km away';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin

    // Watch alerts stream (Firestore) and location for distance calculations
    final alertsAsync = ref.watch(activeAlertsProvider);
    final locationService = ref.watch(locationServiceProvider);

    // Mark alerts as seen whenever new data arrives AND the Alerts tab is visible.
    // This covers the case where a new alert streams in while the tab is already open.
    // The tab-navigation case (switching TO Alerts) is handled in MainNavigationScreen.
    ref.listen<AsyncValue<List<Map<String, dynamic>>>>(
      activeAlertsProvider,
      (_, next) {
        if (!ref.read(alertsScreenActiveProvider)) return;
        final fid = _currentFid;
        if (fid == null) return;
        next.whenData((alerts) {
          if (alerts.isEmpty) return;
          final alreadySeen = ref.read(seenAlertCacheProvider);
          unawaited(
            markAlertsSeen(alerts, fid, alreadySeen).then((newKeys) {
              if (newKeys.isNotEmpty) {
                ref.read(seenAlertCacheProvider.notifier).update(
                  (s) => {...s, ...newKeys},
                );
              }
            }),
          );
        });
      },
    );

    return FutureBuilder<Position?>(
      future: _getUserPosition(locationService),
      builder: (context, positionSnapshot) {
        final userPosition = positionSnapshot.data;

        return alertsAsync.when(
          data: (alerts) => ListView.builder(
            padding: const EdgeInsets.fromLTRB(AppConstants.screenMargins, 16, AppConstants.screenMargins, 16),
            itemCount: alerts.length,
            itemBuilder: (context, index) {
              final alert = alerts[index];
              final distance = _calculateDistance(
                alert['exact_lat'] as double?,
                alert['exact_lng'] as double?,
                userPosition,
              );
              return _buildAlertCard(alert, distance);
            },
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Unable to load alerts. Please check your connection.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAlertCard(Map<String, dynamic> alert, double? distance) {
    // Calculate time ago from timestamp
    final timestamp = alert['timestamp'] as int? ?? 0;
    final alertTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final timeAgo = _formatTimeAgo(DateTime.now().difference(alertTime));
    
    // Format distance display as a range
    final distanceText = distance != null ? _formatDistanceRange(distance) : 'Distance unknown';
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(0),
        border: Border.all(color: Colors.grey.shade200, width: 1),

      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status and Distance
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.accentRed,
                      borderRadius: BorderRadius.zero,
                    ),
                    child: const Text(
                      'ACTIVE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '$distanceText • $timeAgo',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // Sender Name
          Text(
            'Emergency: ${alert['name'] ?? 'Unknown User'}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          
          const SizedBox(height: 8),
          
          // Location and Message
          Text(
            '📍 ${alert['approx_loc'] ?? 'Unknown Location'}',
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.neutralGrey,
              height: 1.4,
            ),
          ),
          
          if (alert['message'] != null && alert['message'].isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '💬 ${alert['message']}',
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.primaryBlack,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ],

          // Photo thumbnails (if sender attached photos)
          if (alert['photo_urls'] != null &&
              (alert['photo_urls'] as List).isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.photo_camera, size: 14, color: AppTheme.neutralGrey),
                const SizedBox(width: 4),
                Text(
                  '${(alert['photo_urls'] as List).length} photo${(alert['photo_urls'] as List).length > 1 ? 's' : ''} from scene',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.neutralGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 80,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: (alert['photo_urls'] as List).length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final url = (alert['photo_urls'] as List)[i] as String;
                  return GestureDetector(
                    onTap: () => _viewPhoto(context, url, i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.network(
                        url, width: 80, height: 80, fit: BoxFit.cover,
                        loadingBuilder: (ctx, child, progress) {
                          if (progress == null) return child;
                          return Container(width: 80, height: 80,
                            color: Colors.grey.shade100,
                            child: const Center(child: CircularProgressIndicator(strokeWidth: 2)));
                        },
                        errorBuilder: (_, __, ___) => Container(width: 80, height: 80,
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.broken_image, color: Colors.grey)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          // Voice note player (if sender recorded one)
          if (alert['voice_url'] != null &&
              (alert['voice_url'] as String).isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.mic, size: 14, color: AppTheme.neutralGrey),
                const SizedBox(width: 4),
                const Text(
                  'Voice note from sender',
                  style: TextStyle(fontSize: 12, color: AppTheme.neutralGrey, fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _AlertVoicePlayer(url: alert['voice_url'] as String),
          ],
          
          const SizedBox(height: 20),
          
          // Action Buttons — row 1: CALL + DIRECTIONS
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlack,
                    borderRadius: BorderRadius.circular(0),
                  ),
                  child: InkWell(
                    onTap: () => _showCallDialog(alert),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.phone,
                          color: AppTheme.pureWhite,
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'CALL',
                            style: TextStyle(
                              color: AppTheme.pureWhite,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.05,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlack,
                    borderRadius: BorderRadius.circular(0),
                  ),
                  child: InkWell(
                    onTap: () => _getDirections(
                      alert['exact_lat'] as double?,
                      alert['exact_lng'] as double?,
                      alert['approx_loc'] as String?,
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.directions,
                          color: AppTheme.pureWhite,
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'DIRECTIONS',
                            style: TextStyle(
                              color: AppTheme.pureWhite,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.05,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Row 2: CHAT — full width, outlined style to visually differentiate
          // from the primary emergency actions above
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: () => _openChat(alert),
              icon: const Icon(Icons.chat_bubble_outline, size: 16),
              label: const Text(
                'CHAT',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryBlack,
                side: const BorderSide(color: AppTheme.primaryBlack, width: 1),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Format duration into human-readable "time ago" string
  String _formatTimeAgo(Duration duration) {
    if (duration.inMinutes < 1) {
      return 'Just now';
    } else if (duration.inMinutes < 60) {
      return '${duration.inMinutes}m ago';
    } else if (duration.inHours < 24) {
      return '${duration.inHours}h ago';
    } else {
      return '${duration.inDays}d ago';
    }
  }

  /// Open (or create) a 1:1 chat with the person who sent this alert.
  /// Only volunteers (non-senders) see this button; the alerts list already
  /// excludes the user's own alert, so no extra guard is needed here.
  void _openChat(Map<String, dynamic> alert) {
    if (_currentFid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Still loading your profile. Please try again.'),
          backgroundColor: AppTheme.accentRed,
        ),
      );
      return;
    }

    final senderFid = alert['sender_id'] as String? ?? '';
    final senderName = alert['sender_name'] as String? ?? 'Unknown';
    final district = alert['district'] as String? ?? '';

    if (senderFid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to start chat. Sender info unavailable.'),
          backgroundColor: AppTheme.accentRed,
        ),
      );
      return;
    }

    // Sorted FIDs → deterministic conversation ID
    final parts = [_currentFid!, senderFid]..sort();
    final convId = parts.join('_');

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          convId: convId,
          otherFid: senderFid,
          otherName: senderName,
          district: district,
          shouldInitiate: true,
        ),
      ),
    );
  }

  /// Show call dialog with phone number (privacy-aware)
  /// Phone numbers are only shown for active alerts
  void _showCallDialog(Map<String, dynamic> alert) {
    final phoneNumber = alert['mobile_number'] as String?;
    final name = alert['name'] as String? ?? 'Unknown User';
    
    if (phoneNumber == null || phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Phone number not available'),
          backgroundColor: AppTheme.accentRed,
        ),
      );
      return;
    }
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        title: Text('Call $name?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Emergency contact information:',
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              phoneNumber,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryBlack,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'This number is visible only while this emergency is active.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _makePhoneCall(phoneNumber);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Call'),
          ),
        ],
      ),
    );
  }

  void _viewPhoto(BuildContext context, String url, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text('Scene photo ${index + 1}'),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Image.network(
                url,
                fit: BoxFit.contain,
                loadingBuilder: (ctx, child, progress) {
                  if (progress == null) return child;
                  return const CircularProgressIndicator(color: Colors.white);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _makePhoneCall(String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      await launchUrl(phoneUri);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open phone dialer'),
            backgroundColor: AppTheme.accentRed,
          ),
        );
      }
    }
  }

  void _getDirections(double? latitude, double? longitude, String? fallbackLocation) async {
    try {
      Uri mapsUri;
      
      // Prefer exact coordinates if available
      if (latitude != null && longitude != null) {
        // Use exact coordinates for Google Maps
        mapsUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$latitude,$longitude');
      } else if (fallbackLocation != null && fallbackLocation.isNotEmpty) {
        // Fall back to location name search
        final String encodedLocation = Uri.encodeComponent(fallbackLocation);
        mapsUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$encodedLocation');
      } else {
        throw Exception('No location data available');
      }
      
      // Launch external maps app
      await launchUrl(mapsUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open maps application'),
            backgroundColor: AppTheme.accentRed,
          ),
        );
      }
    }
  }
}
/// Compact voice note player shown on the volunteer alert card
class _AlertVoicePlayer extends StatefulWidget {
  final String url;
  const _AlertVoicePlayer({required this.url});

  @override
  State<_AlertVoicePlayer> createState() => _AlertVoicePlayerState();
}

class _AlertVoicePlayerState extends State<_AlertVoicePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
      setState(() => _playing = false);
    } else {
      await _player.setUrl(widget.url);
      await _player.play();
      setState(() => _playing = true);
      _player.playerStateStream.firstWhere(
        (s) => s.processingState == ProcessingState.completed,
      ).then((_) { if (mounted) setState(() => _playing = false); }).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.zero,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _toggle,
            child: Container(
              width: 32, height: 32,
              color: AppTheme.primaryBlack,
              child: Icon(
                _playing ? Icons.pause : Icons.play_arrow,
                color: Colors.white, size: 18,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: List.generate(22, (i) {
                final double h = [5.0,9.0,14.0,7.0,18.0,10.0,16.0,7.0,12.0,5.0,
                  16.0,9.0,20.0,7.0,12.0,5.0,9.0,14.0,7.0,11.0,18.0,5.0][i];
                return Container(
                  width: 2.5, height: h,
                  margin: const EdgeInsets.only(right: 2),
                  decoration: BoxDecoration(
                    color: _playing ? AppTheme.primaryBlack : Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(width: 8),
          StreamBuilder<Duration>(
            stream: _player.positionStream,
            builder: (context, snap) {
              final pos = snap.data ?? Duration.zero;
              final dur = _player.duration ?? Duration.zero;
              final show = _playing ? pos : dur;
              final s = show.inSeconds % 60;
              final m = show.inMinutes;
              return Text(
                '$m:${s.toString().padLeft(2,'0')}',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              );
            },
          ),
        ],
      ),
    );
  }
}
