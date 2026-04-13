import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:just_audio/just_audio.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/app_constants.dart';
import '../core/providers/district_provider.dart';
import '../core/providers/location_provider.dart';
import '../core/providers/sos_state_provider.dart';
import '../core/providers/alerts_provider.dart';
import '../core/services/profile_service.dart';
import '../services/sos_service.dart';
import '../services/district_subscription_service.dart';
import '../core/services/sos_photo_service.dart';
import '../core/services/sos_voice_service.dart';
import 'onboarding_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  bool _isSendingSOS = false;
  final TextEditingController _messageController = TextEditingController();
  String? _currentDistrict;

  final SosPhotoService _photoService = SosPhotoService();
  bool _isUploadingPhoto = false;

  final SosVoiceService _voiceService = SosVoiceService();
  bool _isUploadingVoice = false;

  double _holdProgress = 0.0;
  Timer? _holdTimer;

  final _districtService = DistrictSubscriptionService();

  Future<bool>? _locationPermissionFuture;
  Future<String?>? _locationAddressFuture;

  @override
  void initState() {
    super.initState();
    _initializeFutures();
    _checkAndInitializeDistrictSubscription();
  }

  void _checkAndInitializeDistrictSubscription() {
    Future.microtask(() async {
      if (kDebugMode) {
        const testDistrict = 'udupi';
        const testState = 'Karnataka';
        final subscribed =
            await _districtService.subscribeToDistrict(testDistrict);
        if (subscribed && mounted) {
          setState(() => _currentDistrict = testDistrict);
          ref.invalidate(currentDistrictProvider);
          unawaited(_districtService.registerSubscribedUser(testDistrict,
              state: testState));
        }
        return;
      }
      final locationService = ref.read(locationServiceProvider);
      final hasPermission = await locationService.hasLocationPermission();
      if (!hasPermission) return;
      final district = await _districtService
          .initializeDistrictSubscription(locationService);
      if (district != null && mounted) {
        setState(() => _currentDistrict = district);
        ref.invalidate(currentDistrictProvider);
      }
    });
  }

  void _initializeFutures() {
    final locationService = ref.read(locationServiceProvider);
    _locationPermissionFuture = locationService.hasLocationPermission();
  }

  void _refreshFutures() {
    setState(() {
      _locationAddressFuture = null;
      _initializeFutures();
    });
  }

  Future<String?> _getCurrentDistrict() async {
    if (_currentDistrict != null) return _currentDistrict;
    try {
      final locationService = ref.read(locationServiceProvider);
      final district = await locationService.getCurrentDistrict();
      if (district != null && mounted) {
        setState(() => _currentDistrict = district);
      }
      return district;
    } catch (e) {
      debugPrint('Failed to get current district: $e');
      return null;
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _holdTimer?.cancel();
    super.dispose();
  }

  // ─── BUILD ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final sosState = ref.watch(sosStateProvider);

    if (sosState.isLoaded && sosState.isActive) {
      return _buildActiveLayout(sosState);
    }
    return _buildIdleLayout(sosState);
  }

  // ─── ACTIVE LAYOUT ────────────────────────────────────────────────────────

  Widget _buildActiveLayout(dynamic sosState) {
    return Column(
      children: [
        const RrtHeader(),

        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.screenMargins,
                20,
                AppConstants.screenMargins,
                AppConstants.screenMargins,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLocationRow(),
                  const SizedBox(height: 16),

                  // Active SOS card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on,
                            color: AppTheme.accentRed, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                sosState.location ?? 'Emergency Location',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryBlack,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Consumer(
                                builder: (context, ref, _) {
                                  final senderId = sosState.senderId;
                                  if (senderId == null) {
                                    return const Text('District notified',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.neutralGrey));
                                  }
                                  final seenAsync = ref.watch(
                                      myAlertSeenCountProvider(senderId));
                                  final count = seenAsync.valueOrNull ?? 0;
                                  return Text(
                                    count > 0
                                        ? '$count ${count == 1 ? 'person' : 'people'} seen · District notified'
                                        : 'District notified',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: count > 0
                                          ? Colors.green.shade700
                                          : AppTheme.neutralGrey,
                                      fontWeight: count > 0
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        if (sosState.senderId != null) ...[
                          const SizedBox(width: 8),
                          _SosCountdownBadge(senderId: sosState.senderId!),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Section eyebrow — same style as onboarding
                  const Text(
                    'ADD TO YOUR ALERT',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 2.0,
                      color: AppTheme.neutralGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (sosState.senderId != null)
                    _SosPhotoSection(
                      senderId: sosState.senderId!,
                      photoService: _photoService,
                      isUploadingPhoto: _isUploadingPhoto,
                      onUploadStart: () =>
                          setState(() => _isUploadingPhoto = true),
                      onUploadEnd: () =>
                          setState(() => _isUploadingPhoto = false),
                    ),

                  const SizedBox(height: 8),

                  if (sosState.senderId != null)
                    _SosVoiceSection(
                      senderId: sosState.senderId!,
                      voiceService: _voiceService,
                      isUploading: _isUploadingVoice,
                      onUploadStart: () =>
                          setState(() => _isUploadingVoice = true),
                      onUploadEnd: () =>
                          setState(() => _isUploadingVoice = false),
                    ),
                ],
              ),
            ),
          ),
        ),

        // STOP SOS — same _BottomBar pattern as onboarding
        _HomeBottomBar(
          label: _isSendingSOS ? 'STOPPING...' : 'STOP SOS',
          loading: _isSendingSOS,
          onTap: _isSendingSOS ? null : _handleStopSOS,
        ),
      ],
    );
  }

  // ─── IDLE LAYOUT ──────────────────────────────────────────────────────────

  Widget _buildIdleLayout(dynamic sosState) {
    return Column(
      children: [
        const RrtHeader(),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppConstants.screenMargins,
              20,
              AppConstants.screenMargins,
              AppConstants.screenMargins,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLocationRow(),

                const SizedBox(height: 24),

                // Warning box — same style as T&C screen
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

                const SizedBox(height: 36),

                if (!sosState.isLoaded) ...[
                  const Center(
                    child: Column(
                      children: [
                        CircularProgressIndicator(
                            color: AppTheme.primaryBlack, strokeWidth: 2),
                        SizedBox(height: 12),
                        Text('Loading emergency controls...',
                            style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.neutralGrey)),
                      ],
                    ),
                  ),
                ] else if (!sosState.isActive) ...[
                  Center(
                    child: GestureDetector(
                      onLongPressStart: (_) => _startHoldTimer(),
                      onLongPressEnd: (_) => _cancelHoldTimer(),
                      onLongPressCancel: () => _cancelHoldTimer(),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (_holdProgress > 0)
                            SizedBox(
                              width: _SosButton.glowDiameter + 20,
                              height: _SosButton.glowDiameter + 20,
                              child: CircularProgressIndicator(
                                value: _holdProgress,
                                strokeWidth: 6,
                                backgroundColor: Colors.grey.shade300,
                                valueColor:
                                    const AlwaysStoppedAnimation<Color>(
                                        Colors.green),
                              ),
                            ),
                          _SosButton(isSending: _isSendingSOS),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  Center(
                    child: Text(
                      _holdProgress > 0
                          ? 'Keep holding... ${((1 - _holdProgress) * 3).ceil()}s'
                          : 'Hold for 3 seconds to send alert',
                      style: TextStyle(
                        fontSize: 12,
                        color: _holdProgress > 0
                            ? AppTheme.accentRed
                            : AppTheme.neutralGrey,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Message input — same container + underline style as profile screen
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DESCRIBE THE EMERGENCY',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 2.0,
                            color: AppTheme.neutralGrey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _messageController,
                          maxLines: 1,
                          maxLength: 100,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'What is the situation?',
                            hintStyle: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              color: AppTheme.neutralGrey,
                            ),
                            counterText: '',
                            border: UnderlineInputBorder(
                              borderSide: BorderSide(
                                  color: AppTheme.primaryBlack, width: 1.5),
                            ),
                            focusedBorder: UnderlineInputBorder(
                              borderSide: BorderSide(
                                  color: AppTheme.primaryBlack, width: 1.5),
                            ),
                            enabledBorder: UnderlineInputBorder(
                              borderSide: BorderSide(
                                  color: AppTheme.primaryBlack, width: 1.5),
                            ),
                            contentPadding: EdgeInsets.only(bottom: 8),
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.primaryBlack,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Required before sending.',
                          style: TextStyle(
                              fontSize: 10, color: AppTheme.accentRed),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── LOCATION ROW ─────────────────────────────────────────────────────────

  Widget _buildLocationRow() {
    return Consumer(
      builder: (context, ref, _) {
        final locationService = ref.read(locationServiceProvider);

        return FutureBuilder<bool>(
          future: _locationPermissionFuture,
          builder: (context, permSnap) {
            if (permSnap.connectionState == ConnectionState.waiting) {
              return _locLoading('Checking location...');
            }

            final hasPermission = permSnap.data ?? false;

            if (!hasPermission) {
              return Row(
                children: [
                  const Icon(Icons.location_off,
                      color: AppTheme.accentRed, size: 14),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Location permission required',
                        style: TextStyle(
                            fontSize: 12, color: AppTheme.accentRed)),
                  ),
                  GestureDetector(
                    onTap: () async {
                      final granted =
                          await locationService.requestLocationPermission();
                      if (granted) {
                        _refreshFutures();
                        _checkAndInitializeDistrictSubscription();
                      }
                    },
                    child: const Text('Allow',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryBlack,
                          decoration: TextDecoration.underline,
                        )),
                  ),
                ],
              );
            }

            _locationAddressFuture ??= locationService.getCurrentAddress();

            return FutureBuilder<String?>(
              future: _locationAddressFuture,
              builder: (context, addrSnap) {
                if (addrSnap.connectionState == ConnectionState.waiting) {
                  return _locLoading('Getting location...');
                }

                final address = addrSnap.data;
                final hasAddress =
                    address != null && address != 'Address unavailable';

                return Row(
                  children: [
                    Icon(
                      hasAddress ? Icons.location_on : Icons.location_off,
                      color: hasAddress
                          ? AppTheme.primaryBlack
                          : AppTheme.accentRed,
                      size: 14,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        address ?? 'Location unavailable',
                        style: TextStyle(
                          fontSize: 12,
                          color: hasAddress
                              ? AppTheme.primaryBlack
                              : AppTheme.accentRed,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _locationAddressFuture = null),
                      child: const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(Icons.refresh,
                            size: 16, color: AppTheme.neutralGrey),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _locLoading(String text) {
    return Row(
      children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: AppTheme.neutralGrey),
        ),
        const SizedBox(width: 8),
        Text(text,
            style: const TextStyle(
                fontSize: 12, color: AppTheme.neutralGrey)),
      ],
    );
  }

  // ─── SOS LOGIC ────────────────────────────────────────────────────────────

  Future<bool> _checkEmergencyDisclaimerAcknowledgment() async {
    final prefs = await SharedPreferences.getInstance();
    final acknowledged =
        prefs.getBool('emergency_disclaimer_acknowledged') ?? false;
    if (acknowledged) return true;
    if (!mounted) return false;

    final userAcknowledged = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.zero),
        title: Row(
          children: [
            Icon(Icons.warning_amber,
                color: Colors.orange.shade700, size: 24),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Important Notice',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This alert notifies volunteer community members only.',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.5),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  'NOT a connection to police, ambulance, or emergency services.',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade900,
                      height: 1.4),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Text(
                  'For life-threatening emergencies, call 112.',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade900,
                      height: 1.4),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Do you understand and wish to proceed?',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.neutralGrey)),
          ),
          SizedBox(
            height: 38,
            child: Material(
              color: AppTheme.primaryBlack,
              child: InkWell(
                onTap: () => Navigator.pop(context, true),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: Center(
                    child: Text('I UNDERSTAND',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                            letterSpacing: 1.2)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );

    if (userAcknowledged == true) {
      await prefs.setBool('emergency_disclaimer_acknowledged', true);
      return true;
    }
    return false;
  }

  void _startHoldTimer() async {
    if (_isSendingSOS || _holdTimer != null) return;

    if (_messageController.text.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please describe the emergency before sending.'),
          backgroundColor: AppTheme.accentRed,
          duration: Duration(seconds: 3),
        ));
      }
      return;
    }

    final acknowledged = await _checkEmergencyDisclaimerAcknowledgment();
    if (!acknowledged) return;

    const totalDuration = Duration(milliseconds: 3000);
    const tickInterval = Duration(milliseconds: 50);
    final totalTicks =
        totalDuration.inMilliseconds ~/ tickInterval.inMilliseconds;
    int currentTick = 0;

    _holdTimer = Timer.periodic(tickInterval, (timer) {
      currentTick++;
      setState(() => _holdProgress = currentTick / totalTicks);
      if (_holdProgress >= 1.0) {
        timer.cancel();
        _holdTimer = null;
        _holdProgress = 0.0;
        _handleSOSPress();
      }
    });
  }

  void _cancelHoldTimer() {
    _holdTimer?.cancel();
    _holdTimer = null;
    setState(() => _holdProgress = 0.0);
  }

  Future<void> _handleSOSPress() async {
    final sosService = ref.read(sosServiceProvider);
    final locationService = ref.read(locationServiceProvider);
    setState(() => _isSendingSOS = true);

    try {
      final hasPermission = await locationService.hasLocationPermission();
      if (!hasPermission) {
        _snack('❌ Location permission required.');
        return;
      }

      final locationData =
          await locationService.getCurrentLocation(forceFresh: true);
      if (locationData == null) {
        _snack('❌ Unable to get current location.');
        return;
      }

      final currentPosition = Position(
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

      final senderId = await FirebaseInstallations.instance.getId();
      final userName =
          await ProfileService.getUserName() ?? 'Emergency Contact';
      final userMobile = await ProfileService.getUserMobile() ?? '';
      final currentAddress =
          await locationService.getCurrentAddress() ?? 'Location unavailable';
      final district = await _getCurrentDistrict();

      if (!mounted) return;

      final confirmed =
          await _showConfirmDialog(userName, userMobile, currentAddress);
      if (confirmed != true) return;

      final response = await sosService.sendSOSAlert(
        sosType: 'sos_alert',
        location: currentPosition,
        userInfo: {
          'deviceId': 'mobile-device',
          'platform': 'flutter',
          'appVersion': '1.0.0',
          'name': userName,
          'mobile_number': userMobile,
          'timestamp': DateTime.now().toIso8601String(),
          'message': _messageController.text.trim(),
          'location': currentAddress,
          'district': district,
        },
      );

      if (response.success) {
        await ref
            .read(sosStateProvider.notifier)
            .activate(senderId: senderId, location: currentAddress);
        if (!mounted) return;
        _snack('✅ Emergency alert sent successfully!', color: Colors.green);
      } else {
        _snack('❌ ${response.error ?? "Failed to send emergency alert"}');
      }
    } catch (e) {
      final msg = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('Error: ', '');
      _snack('❌ Emergency alert failed: $msg');
    } finally {
      if (mounted) setState(() => _isSendingSOS = false);
    }
  }

  Future<bool?> _showConfirmDialog(
      String userName, String userMobile, String currentAddress) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.zero),
        title: const Text('Confirm Emergency Alert',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will share your info with volunteers in your district:',
              style: TextStyle(fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 12),
            _infoRow(Icons.person, 'Name', userName),
            const SizedBox(height: 8),
            _infoRow(Icons.phone, 'Phone', userMobile),
            const SizedBox(height: 8),
            _infoRow(Icons.location_on, 'Location', currentAddress),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: const Text(
                'Your phone number will be visible to volunteers.',
                style: TextStyle(fontSize: 11, height: 1.4),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.neutralGrey)),
          ),
          SizedBox(
            height: 38,
            child: Material(
              color: AppTheme.accentRed,
              child: InkWell(
                onTap: () => Navigator.pop(context, true),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: Center(
                    child: Text('SEND ALERT',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                            letterSpacing: 1.2)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Future<void> _handleStopSOS() async {
    final activeSenderId = ref.read(sosStateProvider).senderId;
    if (activeSenderId == null) return;

    final sosService = ref.read(sosServiceProvider);
    final locationService = ref.read(locationServiceProvider);
    setState(() => _isSendingSOS = true);

    try {
      final hasPermission = await locationService.hasLocationPermission();
      if (!hasPermission) {
        _snack('❌ Location permission required to stop alert.');
        return;
      }

      final locationData =
          await locationService.getCurrentLocation(forceFresh: true);
      if (locationData == null) {
        _snack('❌ Unable to get current location.');
        return;
      }

      final currentPosition = Position(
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

      final userName =
          await ProfileService.getUserName() ?? 'Emergency Contact';
      final userMobile = await ProfileService.getUserMobile() ?? '';
      final currentAddress =
          await locationService.getCurrentAddress() ?? 'Location unavailable';
      final district = await _getCurrentDistrict();

      final response = await sosService.sendSOSAlert(
        sosType: 'stop',
        location: currentPosition,
        userInfo: {
          'deviceId': 'mobile-device',
          'platform': 'flutter',
          'appVersion': '1.0.0',
          'name': userName,
          'mobile_number': userMobile,
          'timestamp': DateTime.now().toIso8601String(),
          'location': currentAddress,
          'district': district,
        },
      );

      if (response.success) {
        await _photoService.deleteAllPhotos(activeSenderId);
        await _voiceService.deleteVoiceRecording(activeSenderId);
        await ref.read(sosStateProvider.notifier).deactivate();
        if (!mounted) return;
        _snack('✅ Emergency alert stopped successfully',
            color: Colors.green);
      } else {
        _snack(
            '❌ ${response.error ?? "Failed to stop emergency alert"}');
      }
    } catch (e) {
      final msg = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('Error: ', '');
      _snack('❌ Stop request failed: $msg');
    } finally {
      if (mounted) setState(() => _isSendingSOS = false);
    }
  }

  void _snack(String msg,
      {Color color = AppTheme.accentRed,
      Duration duration = const Duration(seconds: 4)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(msg), backgroundColor: color, duration: duration),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: AppTheme.neutralGrey),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.neutralGrey,
                      fontWeight: FontWeight.w500)),
              Text(value,
                  style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.primaryBlack,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── HOME BOTTOM BAR ──────────────────────────────────────────────────────────
// Exact same pattern as _BottomBar in onboarding_screen.dart

class _HomeBottomBar extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;

  const _HomeBottomBar({
    required this.label,
    required this.onTap,
    this.loading = false,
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
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: Material(
          color: AppTheme.primaryBlack,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: loading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('STOPPING...',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                              letterSpacing: 1.4,
                            )),
                      ],
                    )
                  : const Text('STOP SOS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                        letterSpacing: 1.4,
                      )),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── SOS BUTTON (design tokens unchanged) ─────────────────────────────────────

class _SosButton extends StatelessWidget {
  final bool isSending;
  const _SosButton({this.isSending = false});

  static const double buttonDiameter = 176.4;
  static const double glowDiameter = 185.2;
  static const double borderWidth = 5.4;
  static const double fontSize = 39.7;

  static const Color redLight = Color(0xFFFF4D4D);
  static const Color redDark = Color(0xFFB30000);
  static const Color borderRed = Color(0xFFCC0000);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: glowDiameter,
      height: glowDiameter,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: glowDiameter,
            height: glowDiameter,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color.fromRGBO(255, 0, 0, 0.15),
                  blurRadius: 40,
                  spreadRadius: 6,
                ),
              ],
            ),
          ),
          Container(
            width: buttonDiameter,
            height: buttonDiameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.3, -0.3),
                radius: 0.8,
                colors: [redLight, redDark],
              ),
              border: Border.all(color: borderRed, width: borderWidth),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(255, 255, 255, 0.45),
                  offset: Offset(0, 4),
                  blurRadius: 8,
                ),
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.4),
                  offset: Offset(0, -4),
                  blurRadius: 8,
                ),
                BoxShadow(
                  color: Color.fromRGBO(179, 0, 0, 0.25),
                  blurRadius: 24,
                ),
              ],
            ),
            child: Center(
              child: isSending
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 3),
                        const SizedBox(height: 8),
                        Text('Sending...',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            )),
                      ],
                    )
                  : Text('SOS',
                      style: GoogleFonts.inter(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        letterSpacing: -0.5,
                        color: Colors.white,
                      )),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── PHOTO SECTION ────────────────────────────────────────────────────────────

class _SosPhotoSection extends StatelessWidget {
  final String senderId;
  final SosPhotoService photoService;
  final bool isUploadingPhoto;
  final VoidCallback onUploadStart;
  final VoidCallback onUploadEnd;

  const _SosPhotoSection({
    required this.senderId,
    required this.photoService,
    required this.isUploadingPhoto,
    required this.onUploadStart,
    required this.onUploadEnd,
  });

  Future<void> _capturePhoto(BuildContext context) async {
    onUploadStart();
    try {
      final urls = await photoService.photoUrlsStream(senderId).first;
      if (urls.length >= kMaxSosPhotos) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Maximum 3 photos per alert.'),
            backgroundColor: AppTheme.accentRed,
          ));
        }
        return;
      }
      final String? url = await photoService.captureAndUpload(
        senderId: senderId,
        currentPhotoCount: urls.length,
      );
      if (!context.mounted) return;
      if (url != null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Photo added to your alert.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('❌ Failed to add photo: $e'),
          backgroundColor: AppTheme.accentRed,
        ));
      }
    } finally {
      onUploadEnd();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<String>>(
      stream: photoService.photoUrlsStream(senderId),
      builder: (context, snapshot) {
        final List<String> urls = snapshot.data ?? [];
        final int count = urls.length;
        final bool atMax = count >= kMaxSosPhotos;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Photos ($count/$kMaxSosPhotos)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryBlack,
                      )),
                  if (!atMax)
                    GestureDetector(
                      onTap: isUploadingPhoto
                          ? null
                          : () => _capturePhoto(context),
                      child: Row(
                        children: [
                          if (isUploadingPhoto)
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.primaryBlack),
                            )
                          else
                            const Icon(Icons.camera_alt,
                                size: 13,
                                color: AppTheme.primaryBlack),
                          const SizedBox(width: 4),
                          Text(
                            isUploadingPhoto ? 'Uploading...' : 'Add Photo',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryBlack,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (urls.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 90,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: urls.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) =>
                        _PhotoThumb(url: urls[i], index: i),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text('Add up to 3 live photos to help responders.',
                    style: TextStyle(
                        fontSize: 11, color: Colors.grey.shade500)),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  final String url;
  final int index;
  const _PhotoThumb({required this.url, required this.index});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => _FullScreenPhoto(url: url, index: index))),
      child: Image.network(
        url,
        width: 90,
        height: 90,
        fit: BoxFit.cover,
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return Container(
            width: 90,
            height: 90,
            color: Colors.grey.shade100,
            child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2)),
          );
        },
        errorBuilder: (_, __, ___) => Container(
          width: 90,
          height: 90,
          color: Colors.grey.shade200,
          child: const Icon(Icons.broken_image, color: Colors.grey),
        ),
      ),
    );
  }
}

class _FullScreenPhoto extends StatelessWidget {
  final String url;
  final int index;
  const _FullScreenPhoto({required this.url, required this.index});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Photo ${index + 1}'),
      ),
      body: Center(
        child: InteractiveViewer(
          child: Image.network(url, fit: BoxFit.contain,
              loadingBuilder: (ctx, child, progress) {
            if (progress == null) return child;
            return const CircularProgressIndicator(color: Colors.white);
          }),
        ),
      ),
    );
  }
}

// ─── VOICE SECTION ────────────────────────────────────────────────────────────

class _SosVoiceSection extends StatefulWidget {
  final String senderId;
  final SosVoiceService voiceService;
  final bool isUploading;
  final VoidCallback onUploadStart;
  final VoidCallback onUploadEnd;

  const _SosVoiceSection({
    required this.senderId,
    required this.voiceService,
    required this.isUploading,
    required this.onUploadStart,
    required this.onUploadEnd,
  });

  @override
  State<_SosVoiceSection> createState() => _SosVoiceSectionState();
}

class _SosVoiceSectionState extends State<_SosVoiceSection> {
  bool _isRecording = false;
  Duration _elapsed = Duration.zero;
  File? _recordedFile;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startRecording() async {
    final bool started =
        await widget.voiceService.startRecording(widget.senderId);
    if (!started) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Microphone permission required.'),
          backgroundColor: AppTheme.accentRed,
        ));
      }
      return;
    }
    setState(() {
      _isRecording = true;
      _elapsed = Duration.zero;
      _recordedFile = null;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _elapsed += const Duration(seconds: 1));
      if (_elapsed >= kMaxVoiceDuration) _stopRecording();
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    final File? file = await widget.voiceService.stopRecording();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _recordedFile = file;
    });
    if (file != null) {
      widget.onUploadStart();
      final String? url = await widget.voiceService
          .uploadRecording(file: file, senderId: widget.senderId);
      widget.onUploadEnd();
      if (url == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Failed to upload voice note. Please try again.'),
          backgroundColor: AppTheme.accentRed,
        ));
      }
      await widget.voiceService.deleteLocalRecording();
    }
  }

  Future<void> _reRecord() async {
    await widget.voiceService.stopPlayback();
    setState(() {
      _recordedFile = null;
      _elapsed = Duration.zero;
    });
    try {
      await FirebaseFirestore.instance
          .collection('sos_alerts')
          .doc(widget.senderId)
          .update({'voice_url': FieldValue.delete()});
    } catch (_) {}
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${m.toString().padLeft(1, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: widget.voiceService.voiceUrlStream(widget.senderId),
      builder: (context, snapshot) {
        final String? uploadedUrl = snapshot.data;
        final bool hasUploaded =
            uploadedUrl != null && uploadedUrl.isNotEmpty;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Voice note (max 60s)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryBlack,
                      )),
                  if (hasUploaded && !_isRecording)
                    GestureDetector(
                      onTap: _reRecord,
                      child: const Text('Re-record',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.neutralGrey,
                            decoration: TextDecoration.underline,
                          )),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              if (!_isRecording && !hasUploaded && !widget.isUploading)
                Row(
                  children: [
                    GestureDetector(
                      onTap: _startRecording,
                      child: Container(
                        width: 36,
                        height: 36,
                        color: AppTheme.primaryBlack,
                        child: const Icon(Icons.mic,
                            color: Colors.white, size: 18),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('Tap to record',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade500)),
                  ],
                ),

              if (_isRecording)
                Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppTheme.accentRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_fmt(_elapsed),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.accentRed,
                            )),
                        const Spacer(),
                        GestureDetector(
                          onTap: _stopRecording,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            color: AppTheme.primaryBlack,
                            child: const Text('STOP',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  letterSpacing: 1.0,
                                )),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value:
                          _elapsed.inSeconds / kMaxVoiceDuration.inSeconds,
                      backgroundColor: Colors.grey.shade200,
                      color: AppTheme.accentRed,
                      minHeight: 2,
                    ),
                  ],
                ),

              if (widget.isUploading && !_isRecording)
                const Row(
                  children: [
                    SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 10),
                    Text('Uploading voice note...',
                        style: TextStyle(
                            fontSize: 12, color: AppTheme.neutralGrey)),
                  ],
                ),

              if (hasUploaded && !_isRecording && !widget.isUploading)
                _VoicePlayer(
                  url: uploadedUrl,
                  voiceService: widget.voiceService,
                  elapsed: _elapsed,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _VoicePlayer extends StatefulWidget {
  final String url;
  final SosVoiceService voiceService;
  final Duration elapsed;
  const _VoicePlayer(
      {required this.url,
      required this.voiceService,
      required this.elapsed});

  @override
  State<_VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<_VoicePlayer> {
  bool _playing = false;

  Future<void> _toggle() async {
    if (_playing) {
      await widget.voiceService.stopPlayback();
      setState(() => _playing = false);
    } else {
      await widget.voiceService.playFromUrl(widget.url);
      setState(() => _playing = true);
      widget.voiceService.playerStateStream
          .firstWhere(
              (s) => s.processingState == ProcessingState.completed)
          .then((_) {
        if (mounted) setState(() => _playing = false);
      }).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: _toggle,
          child: Container(
            width: 36,
            height: 36,
            color: AppTheme.primaryBlack,
            child: Icon(
              _playing ? Icons.pause : Icons.play_arrow,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: List.generate(28, (i) {
                  final double h = [
                    6.0, 10.0, 16.0, 8.0, 20.0, 12.0, 18.0, 8.0,
                    14.0, 6.0, 18.0, 10.0, 22.0, 8.0, 14.0, 6.0,
                    10.0, 16.0, 8.0, 12.0, 20.0, 6.0, 14.0, 10.0,
                    18.0, 8.0, 12.0, 6.0
                  ][i];
                  return Container(
                    width: 3,
                    height: h,
                    margin: const EdgeInsets.only(right: 2),
                    decoration: BoxDecoration(
                      color: _playing
                          ? AppTheme.primaryBlack
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 4),
              Text(
                widget.elapsed.inSeconds > 0
                    ? '0:${widget.elapsed.inSeconds.toString().padLeft(2, '0')}'
                    : 'Voice note recorded',
                style: TextStyle(
                    fontSize: 10, color: Colors.grey.shade500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── COUNTDOWN BADGE ──────────────────────────────────────────────────────────

class _SosCountdownBadge extends ConsumerStatefulWidget {
  const _SosCountdownBadge({required this.senderId});
  final String senderId;

  @override
  ConsumerState<_SosCountdownBadge> createState() =>
      _SosCountdownBadgeState();
}

class _SosCountdownBadgeState extends ConsumerState<_SosCountdownBadge> {
  static const Duration _sosTtl = Duration(hours: 1);
  Timer? _ticker;
  Duration _remaining = _sosTtl;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _startOrUpdateTicker(int startMs) {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final elapsed = DateTime.now().millisecondsSinceEpoch - startMs;
      final remaining = _sosTtl - Duration(milliseconds: elapsed);
      setState(() =>
          _remaining = remaining.isNegative ? Duration.zero : remaining);
    });
    final elapsed = DateTime.now().millisecondsSinceEpoch - startMs;
    final remaining = _sosTtl - Duration(milliseconds: elapsed);
    _remaining = remaining.isNegative ? Duration.zero : remaining;
  }

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final tsAsync = ref.watch(myAlertTimestampProvider(widget.senderId));

    return tsAsync.when(
      data: (startMs) {
        if (startMs != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _startOrUpdateTicker(startMs);
          });
        }
        final label = startMs != null ? _format(_remaining) : 'LIVE';
        final isExpiring = _remaining.inMinutes < 5;
        return _badge(
            label, isExpiring ? Colors.orange.shade700 : AppTheme.accentRed);
      },
      loading: () => _badge('LIVE', AppTheme.accentRed),
      error: (_, __) => _badge('LIVE', AppTheme.accentRed),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      color: color,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.5,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
