import 'package:flutter/material.dart';

import '../models/pump_alert.dart';
import '../models/pump_status.dart';
import '../services/firestore_service.dart';
import '../theme/palette.dart';
import '../widgets/alarm_haptics.dart';
import '../widgets/backdrop_controller.dart';
import '../widgets/fade_indexed_stack.dart';
import '../widgets/glass_nav_bar.dart';
import 'alerts_screen.dart';
import 'insights_screen.dart';
import 'live_status_screen.dart';
import 'system_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final FirestoreService _service = FirestoreService();
  // one listener on pumps/pump-1, shared by Live, Insights, Alerts and System
  late final Stream<PumpStatus?> _pump = _service.pumpStream();
  // same query as the Alerts screen, so the Firestore SDK shares one listener
  late final Stream<List<PumpAlert>> _alerts = _service.alertsStream();
  int _index = 0;

  static const int _alertsIndex = 2;

  @override
  void initState() {
    super.initState();
    // the splash is over: show the faint background logo
    WidgetsBinding.instance
        .addPostFrameCallback((_) => backdropLogoVisible.value = true);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // page colour near the bottom of the body: content fades into it
    final fade = Palette.pageAt(dark, 0.9);

    return StreamBuilder<List<PumpAlert>>(
      stream: _alerts,
      builder: (context, alertSnap) {
        final data = alertSnap.data;
        // events, not raw documents: matches what the Alerts screen shows
        final unack = data == null ? 0 : countUnacknowledgedEvents(data);

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: StreamBuilder<PumpStatus?>(
                    stream: _pump,
                    builder: (context, snap) => AlarmHaptics(
                      pump: snap,
                      child: FadeIndexedStack(
                        index: _index,
                        children: [
                          LiveStatusScreen(
                            pump: snap,
                            unacknowledged: unack,
                            onOpenAlerts: () =>
                                setState(() => _index = _alertsIndex),
                          ),
                          InsightsScreen(pump: snap, service: _service),
                          AlertsScreen(
                            service: _service,
                            threshold: snap.data?.threshold,
                          ),
                          SystemScreen(pump: snap),
                        ],
                      ),
                    ),
                  ),
                ),
                // soft fade instead of a hard cut above the floating bar
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 28,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [fade.withValues(alpha: 0), fade],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: GlassNavBar(
            selectedIndex: _index,
            onSelected: (i) => setState(() => _index = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.monitor_heart_outlined),
                selectedIcon: Icon(Icons.monitor_heart),
                label: 'Live',
              ),
              const NavigationDestination(
                icon: Icon(Icons.analytics_outlined),
                selectedIcon: Icon(Icons.analytics),
                label: 'Insights',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: unack > 0,
                  label: Text('$unack'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: unack > 0,
                  label: Text('$unack'),
                  child: const Icon(Icons.notifications),
                ),
                label: 'Alerts',
              ),
              const NavigationDestination(
                icon: Icon(Icons.hub_outlined),
                selectedIcon: Icon(Icons.hub),
                label: 'System',
              ),
            ],
          ),
        );
      },
    );
  }
}