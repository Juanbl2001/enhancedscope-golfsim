// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'screens/connect_screen.dart';
import 'screens/field_screen.dart';
import 'screens/guide_screen.dart';
import 'screens/range_screen.dart';
import 'screens/sessions_screen.dart';
import 'screens/tracer_screen.dart';
import 'state/sim_state.dart';
import 'theme/app_theme.dart';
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
  late final SimState _state = SimState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SimStateScope(
      notifier: _state,
      child: MaterialApp(
        title: 'LM1 Simulator',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  static const _screens = [
    RangeScreen(),
    FieldScreen(),
    TracerScreen(),
    SessionsScreen(),
    ConnectScreen(),
    GuideScreen(),
  ];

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
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: narrow
                        ? const BrandLogo(size: 28, compact: true)
                        : const BrandLogo(size: 30),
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
          NavigationDestination(icon: Icon(Icons.golf_course_outlined), selectedIcon: Icon(Icons.golf_course), label: 'Range'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Field'),
          NavigationDestination(icon: Icon(Icons.show_chart_outlined), selectedIcon: Icon(Icons.show_chart), label: 'Tracer'),
          NavigationDestination(icon: Icon(Icons.history_outlined), selectedIcon: Icon(Icons.history), label: 'Sessions'),
          NavigationDestination(icon: Icon(Icons.bluetooth_searching_outlined), selectedIcon: Icon(Icons.bluetooth_searching), label: 'Connect'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Guide'),
        ],
      ),
    );
  }
}
