// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../state/sim_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import 'brand_logo.dart';

/// Left sidebar. Opens from the header logo. Holds appearance settings
/// (Light / Dark / System), a guide shortcut, and the about blurb.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final state = SimStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Drawer(
      backgroundColor: isDark ? AppColors.surface : Colors.white,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
          children: [
            // ---- Header ----
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: BrandLogo(size: 34),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                'Practice board for the Shot Scope LM1',
                style: TextStyle(
                  color: isDark
                      ? AppColors.textSecondary
                      : const Color(0xFF6B7360),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 8),

            // ---- Appearance ----
            _DrawerSection(isDark: isDark, label: 'Appearance'),
            _ThemeRow(
              icon: LucideIcons.sunMedium,
              title: 'Light',
              selected: state.themeMode == ThemeMode.light,
              isDark: isDark,
              onTap: () => state.setThemeMode(ThemeMode.light),
            ),
            _ThemeRow(
              icon: LucideIcons.moon,
              title: 'Dark',
              selected: state.themeMode == ThemeMode.dark,
              isDark: isDark,
              onTap: () => state.setThemeMode(ThemeMode.dark),
            ),
            _ThemeRow(
              icon: LucideIcons.sunMoon,
              title: 'System',
              selected: state.themeMode == ThemeMode.system,
              isDark: isDark,
              onTap: () => state.setThemeMode(ThemeMode.system),
            ),

            // ---- Shortcuts ----
            _DrawerSection(isDark: isDark, label: 'Shortcuts'),
            _ThemeRow(
              icon: LucideIcons.bookOpen,
              title: 'User guide',
              selected: false,
              isDark: isDark,
              onTap: () {
                state.openTab(5);
                Navigator.of(context).pop();
              },
            ),
            _ThemeRow(
              icon: LucideIcons.flag,
              title: 'Range',
              selected: false,
              isDark: isDark,
              onTap: () {
                state.openTab(0);
                Navigator.of(context).pop();
              },
            ),

            // ---- About ----
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'v0.1.0 · Phase 1 (mock data)',
                style: TextStyle(
                  color: isDark
                      ? AppColors.textSecondary.withValues(alpha: 0.7)
                      : const Color(0xFF6B7360),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerSection extends StatelessWidget {
  const _DrawerSection({required this.isDark, required this.label});

  final bool isDark;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: isDark
              ? AppColors.textSecondary
              : const Color(0xFF6B7360),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// One row: icon + title, with a check when selected.
class _ThemeRow extends StatelessWidget {
  const _ThemeRow({
    required this.icon,
    required this.title,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = isDark
        ? AppColors.textSecondary
        : const Color(0xFF6B7360);
    final highlight = isDark
        ? AppColors.surfaceHigh
        : const Color(0xFFF0F2EA);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected ? highlight : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: selected ? AppColors.accentDim : secondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isDark
                          ? AppColors.textPrimary
                          : const Color(0xFF232819),
                      fontSize: 14.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (selected)
                  const Icon(LucideIcons.check, size: 16, color: AppColors.accentDim),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
