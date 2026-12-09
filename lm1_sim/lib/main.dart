import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'screens/connect_screen.dart';
import 'screens/field_screen.dart';
import 'screens/guide_screen.dart';
import 'screens/range_screen.dart';
import 'screens/sessions_screen.dart';
import 'screens/tracer_screen.dart';
import 'state/sim_state.dart';
import 'theme/app_theme.dart';
import 'widgets/app_drawer.dart';
import 'widgets/brand_logo.dart';

void main() {
  runApp(const Lm1SimApp());
}

class Lm1SimApp extends StatefulWidget {
  const Lm1SimApp({super.key});

  @override
  State<Lm1SimApp> createState() => _Lm1SimAppState();
}

class _Lm1SimAppState extends State<Lm1SimApp> {
  late final SimState _state = SimState()..loadThemeMode();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SimStateScope(
      notifier: _state,
      child: ListenableBuilder(
        listenable: _state,
        builder: (context, _) => MaterialApp(
          title: 'OpenGolf',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: _state.themeMode,
          home: const HomeShell(),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with WidgetsBindingObserver {
  int _tab = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// While the app is in the foreground, looks for a command from the PC
  /// upload script every few seconds.
  Timer? _pcPoll;

  static const _screens = [
    RangeScreen(),
    FieldScreen(),
    TracerScreen(),
    SessionsScreen(),
    ConnectScreen(),
    GuideScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      SimStateScope.of(context).syncWithPc();
      _pcPoll?.cancel();
      _pcPoll = Timer.periodic(const Duration(seconds: 2), (_) {
        if (mounted) SimStateScope.of(context).syncWithPc();
      });
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _pcPoll?.cancel();
    }
  }

  @override
  void dispose() {
    _pcPoll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = SimStateScope.of(context);
    final pending = state.pendingTab;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || state.pendingTab == null) return;
        setState(() => _tab = state.pendingTab!);
        state.consumePendingTab();
      });
    }

    final narrow = MediaQuery.sizeOf(context).width < 420;

    return Scaffold(
      key: _scaffoldKey,
      drawer: const AppDrawer(),
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
                  child: Row(
                    children: [
                      // Logo opens the settings sidebar.
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Open menu',
                          onPressed: () =>
                              _scaffoldKey.currentState?.openDrawer(),
                          icon: BrandLogo(
                            size: narrow ? 30 : 32,
                            compact: narrow,
                          ),
                        ),
                      ),
                      const Spacer(),
                      // Bottom-nav-less platforms still need the tabs:
                      // the NavigationBar below is the primary switcher.
                    ],
                  ),
                ),
                Expanded(child: IndexedStack(index: _tab, children: _screens)),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(LucideIcons.flag), selectedIcon: Icon(LucideIcons.flag), label: 'Range'),
          NavigationDestination(icon: Icon(LucideIcons.map), selectedIcon: Icon(LucideIcons.map), label: 'Field'),
          NavigationDestination(icon: Icon(LucideIcons.trendingUp), selectedIcon: Icon(LucideIcons.trendingUp), label: 'Tracer'),
          NavigationDestination(icon: Icon(LucideIcons.history), selectedIcon: Icon(LucideIcons.history), label: 'Sessions'),
          NavigationDestination(icon: Icon(LucideIcons.bluetoothSearching), selectedIcon: Icon(LucideIcons.bluetoothSearching), label: 'Connect'),
          NavigationDestination(icon: Icon(LucideIcons.bookOpen), selectedIcon: Icon(LucideIcons.bookOpen), label: 'Guide'),
        ],
      ),
    );
  }
}
