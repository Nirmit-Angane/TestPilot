import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';

/// Consistent dark-first Android scaffold with SafeArea, optional back bar,
/// sticky bottom action bar, and optional main 3-tab navigation bar.
class TpScaffold extends StatelessWidget {
  const TpScaffold({
    super.key,
    required this.body,
    this.title,
    this.subtitle,
    this.showBack = false,
    this.onBack,
    this.actions,
    this.leading,
    this.bottomBar,
    this.bottomNavIndex,
  });

  final Widget body;
  final String? title;
  final String? subtitle;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  final Widget? leading;
  final Widget? bottomBar;

  /// `0` = Home, `1` = History, `2` = Settings. Null hides the bottom nav bar.
  final int? bottomNavIndex;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.surface1,
        appBar: (title != null || showBack || leading != null || actions != null)
            ? AppBar(
                automaticallyImplyLeading: false,
                leading: leading ??
                    (showBack
                        ? IconButton(
                            onPressed: onBack ?? () => Get.back<void>(),
                            icon: const Icon(Icons.arrow_back),
                            tooltip: 'Back',
                          )
                        : null),
                titleSpacing: (showBack || leading != null) ? 4 : AppSpacing.margin,
                title: title != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(title!, style: AppTypography.titleMd),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: AppTypography.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      )
                    : null,
                actions: actions != null
                    ? <Widget>[
                        ...actions!,
                        const SizedBox(width: AppSpacing.sm),
                      ]
                    : null,
              )
            : null,
        body: SafeArea(child: body),
        bottomNavigationBar: bottomNavIndex != null
            ? _TpBottomNav(currentIndex: bottomNavIndex!)
            // Scaffold leaves this bar behind the keyboard, so lift it.
            : (bottomBar == null
                  ? null
                  : Padding(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      child: bottomBar,
                    )),
      ),
    );
  }
}

class _TpBottomNav extends StatelessWidget {
  const _TpBottomNav({required this.currentIndex});

  final int currentIndex;

  void _onTap(int index) {
    if (index == currentIndex) return;
    switch (index) {
      case 0:
        Get.offAllNamed<void>(AppRoutes.home);
      case 1:
        Get.offAllNamed<void>(AppRoutes.history);
      case 2:
        Get.offAllNamed<void>(AppRoutes.settings);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface0,
        border: Border(top: BorderSide(color: AppColors.surface4)),
      ),
      child: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: _onTap,
        backgroundColor: AppColors.surface0,
        indicatorColor: AppColors.yellow500.withValues(alpha: 0.16),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined, color: AppColors.textTertiary),
            selectedIcon: Icon(Icons.home, color: AppColors.yellow500),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.history, color: AppColors.textTertiary),
            selectedIcon: Icon(Icons.history, color: AppColors.yellow500),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined, color: AppColors.textTertiary),
            selectedIcon: Icon(Icons.settings, color: AppColors.yellow500),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
