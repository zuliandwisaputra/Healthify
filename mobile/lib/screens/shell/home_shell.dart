import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../models/circle.dart';
import '../../providers/circle_provider.dart';
import '../../providers/notification_provider.dart';

/// Satu tab di [AppTabBar].
typedef AppTab = ({IconData icon, IconData selectedIcon, String label});

/// Bottom navigation 5 tab (PRD bagian 5). Memakai StatefulShellRoute
/// sehingga posisi scroll & riwayat tiap tab tidak hilang saat berpindah.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const tabs = <AppTab>[
    (
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: 'Beranda',
    ),
    (
      icon: Icons.edit_note_outlined,
      selectedIcon: Icons.edit_note_rounded,
      label: 'Catat',
    ),
    (
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
      label: 'Circle',
    ),
    (
      icon: Icons.medication_outlined,
      selectedIcon: Icons.medication_rounded,
      label: 'Obat',
    ),
    (
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  void _onSelect(int index) => navigationShell.goBranch(
    index,
    // Ketuk tab yang sedang aktif → kembali ke halaman awal tab itu.
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    final isFirstTab = navigationShell.currentIndex == 0;
    return _OpenTappedNotification(
      child: _NudgeToasts(
        child: PopScope(
          // Tombol kembali Android di tab selain Beranda → pindah ke Beranda dulu.
          canPop: isFirstTab,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _onSelect(0);
          },
          child: Scaffold(
            // Isi tab mengalir di belakang tab bar yang melayang.
            extendBody: true,
            body: navigationShell,
            bottomNavigationBar: AppTabBar(
              tabs: tabs,
              currentIndex: navigationShell.currentIndex,
              onSelect: _onSelect,
            ),
          ),
        ),
      ),
    );
  }
}

/// WebSocket: colek dari anggota circle saat aplikasi terbuka → toast di
/// layar mana pun (PRD FR-4.4). Selama WebSocket tersambung, banner FCM untuk
/// colek tidak ditampilkan agar tidak dobel (lihat main.dart).
class _NudgeToasts extends StatefulWidget {
  const _NudgeToasts({required this.child});

  final Widget child;

  @override
  State<_NudgeToasts> createState() => _NudgeToastsState();
}

class _NudgeToastsState extends State<_NudgeToasts> {
  CircleProvider? _circles;
  StreamSubscription<NudgeAlert>? _subscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final circles = context.read<CircleProvider>();
    if (circles == _circles) return;
    unawaited(_subscription?.cancel());
    _circles = circles;
    _subscription = circles.nudgeAlerts.listen(_show);
  }

  void _show(NudgeAlert alert) {
    if (!mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    final note = alert.message?.trim();
    final text = note == null || note.isEmpty
        ? '${alert.fromName} mencolekmu. Ayo semangat!'
        : '${alert.fromName} mencolekmu: "$note"';
    final router = GoRouter.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.waving_hand_rounded, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(child: Text(text)),
            ],
          ),
          action: SnackBarAction(
            label: 'Lihat',
            onPressed: () =>
                router.go('${AppRoutes.circle}?select=${alert.circleId}'),
          ),
          // SnackBar beraksi bawaannya menetap; toast colek hilang sendiri.
          persist: false,
          duration: const Duration(seconds: 5),
        ),
      );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Deep link FCM: notifikasi yang diketuk (latar/tertutup) dibuka di sini,
/// setelah login & onboarding selesai, dengan go_router.
class _OpenTappedNotification extends StatefulWidget {
  const _OpenTappedNotification({required this.child});

  final Widget child;

  @override
  State<_OpenTappedNotification> createState() =>
      _OpenTappedNotificationState();
}

class _OpenTappedNotificationState extends State<_OpenTappedNotification> {
  NotificationProvider? _notifications;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifications = context.read<NotificationProvider>();
    if (notifications == _notifications) return;
    _notifications?.removeListener(_openPending);
    _notifications = notifications..addListener(_openPending);
    _openPending();
  }

  void _openPending() {
    if (_notifications?.pendingRoute == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = _notifications?.takePendingRoute();
      if (route != null) GoRouter.of(context).go(route);
    });
  }

  @override
  void dispose() {
    _notifications?.removeListener(_openPending);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tab bar putih melayang (gaya "Daun"): tab aktif ditandai pill hijau
/// muda + ikon terisi + warna (bukan warna saja).
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onSelect,
  });

  final List<AppTab> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(28),
      side: BorderSide(color: p.separator),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        bottomInset > 0 ? bottomInset : 14,
      ),
      // Label tab dibatasi 130% agar bar tidak pecah saat font diperbesar.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: shape,
            color: p.card,
            shadows: [
              BoxShadow(
                color: p.shadow,
                blurRadius: 30,
                spreadRadius: -14,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(
                    child: _TabItem(
                      tab: tabs[i],
                      selected: i == currentIndex,
                      onTap: () => onSelect(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final color = selected ? p.onSelectedPill : p.label2;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 54,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? p.selectedPill : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selected ? tab.selectedIcon : tab.icon,
                  size: 24,
                  color: color,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected ? p.onSelectedPill : p.label2,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
