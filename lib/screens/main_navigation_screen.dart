import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import '../core/theme/app_theme.dart';
import '../core/providers/sos_state_provider.dart';
import '../core/providers/alerts_provider.dart';
import '../widgets/rrt_screen_layout.dart';
import 'home_screen.dart';
import 'alerts_screen.dart';
import 'conversations_screen.dart';
import 'profile_screen.dart';
import 'help_screen.dart';

/// Main navigation screen with bottom navigation bar
/// Uses shared RrtScreenContent layout for consistent header across all tabs
class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  DateTime? _lastRefreshTime;
  static const Duration _refreshDebounceInterval = Duration(seconds: 2);
  
  @override
  void initState() {
    super.initState();
    // Register lifecycle observer to detect when app returns to foreground
    WidgetsBinding.instance.addObserver(this);
  }
  
  @override
  void dispose() {
    // Unregister lifecycle observer
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // When app returns to foreground (resumed), refresh SOS state
    // Alerts come from Firestore stream and auto-update
    if (state == AppLifecycleState.resumed) {
      _debouncedSosRefresh();
    }
  }

  void _debouncedSosRefresh() {
    final now = DateTime.now();
    if (_lastRefreshTime != null &&
        now.difference(_lastRefreshTime!) < _refreshDebounceInterval) {
      return;
    }
    _lastRefreshTime = now;
    Future.microtask(() async {
      const maxRetries = 3;
      const retryDelay = Duration(milliseconds: 500);
      for (int attempt = 0; attempt < maxRetries; attempt++) {
        try {
          await ref.read(sosStateProvider.notifier).refreshFromStorage();
          debugPrint('✅ SOS state refreshed (attempt ${attempt + 1})');
          break;
        } catch (e) {
          debugPrint('⚠️ SOS state refresh failed (attempt ${attempt + 1}/$maxRetries): $e');
          if (attempt < maxRetries - 1) await Future.delayed(retryDelay);
        }
      }
    });
  }
  
  // Tab index for the Alerts tab — referenced in alertsScreenActiveProvider logic
  static const int _alertsIndex = 1;

  final List<Widget> _screens = [
    const HomeScreen(),
    const AlertsScreen(),
    const ConversationsScreen(),
    const ProfileScreen(),
    const HelpScreen(),
  ];

  Widget? _getFooterForCurrentTab() {
    switch (_currentIndex) {
      case _alertsIndex:
        return const Center(
          child: Text(
            'CONTACT DETAILS ARE VISIBLE ONLY WHILE AN ALERT IS ACTIVE.',
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.textSecondary,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        );
      default:
        return null;
    }
  }

  void _onTabTap(int index) {
    setState(() => _currentIndex = index);
    // Keep the shared provider in sync so external callers (e.g. notifications)
    // can read the current tab without holding a BuildContext.
    ref.read(activeTabIndexProvider.notifier).state = index;

    final isAlertsTab = index == _alertsIndex;
    ref.read(alertsScreenActiveProvider.notifier).state = isAlertsTab;

    if (isAlertsTab) {
      final alerts = ref.read(activeAlertsProvider).valueOrNull ?? [];
      if (alerts.isNotEmpty) {
        final alreadySeen = ref.read(seenAlertCacheProvider);
        unawaited(
          FirebaseInstallations.instance.getId().then((fid) =>
              markAlertsSeen(alerts, fid, alreadySeen).then((newKeys) {
                if (newKeys.isNotEmpty) {
                  ref.read(seenAlertCacheProvider.notifier).update(
                        (s) => {...s, ...newKeys},
                      );
                }
              })),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Listen for external tab-switch requests (e.g. from notification taps).
    ref.listen<int>(activeTabIndexProvider, (_, newIndex) {
      if (newIndex != _currentIndex &&
          newIndex >= 0 &&
          newIndex < _screens.length) {
        setState(() => _currentIndex = newIndex);
        ref.read(alertsScreenActiveProvider.notifier).state =
            newIndex == _alertsIndex;
      }
    });

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        bottom: false, // Don't apply safe area to bottom - let nav bar handle it
        child: RrtScreenContent(
          showHeader: false,
          headerAlignment: CrossAxisAlignment.start,
          useScrollView: false, // Each screen manages its own scroll behavior
          body: IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),
          footer: _getFooterForCurrentTab(),
        ),
      ),
      // Use Scaffold's bottomNavigationBar property for proper positioning
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.grey, width: 0.5),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onTabTap,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: Colors.black,
          unselectedItemColor: AppTheme.textSecondary,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          iconSize: 22,
          selectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w400,
            letterSpacing: 0.5,
          ),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home),
              label: 'HOME',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.notifications),
              label: 'ALERTS',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.forum_outlined),
              activeIcon: Icon(Icons.forum),
              label: 'CHATS',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person),
              label: 'PROFILE',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.support),
              label: 'HELP',
            ),
          ],
        ),
      ),
    );
  }
}