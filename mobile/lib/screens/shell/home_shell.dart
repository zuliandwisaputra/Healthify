import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Bottom navigation 5 tab (PRD bagian 5). Memakai StatefulShellRoute
/// sehingga posisi scroll & riwayat tiap tab tidak hilang saat berpindah.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: 'Beranda',
    ),
    NavigationDestination(
      icon: Icon(Icons.edit_note_outlined),
      selectedIcon: Icon(Icons.edit_note_rounded),
      label: 'Catat',
    ),
    NavigationDestination(
      icon: Icon(Icons.groups_outlined),
      selectedIcon: Icon(Icons.groups_rounded),
      label: 'Circle',
    ),
    NavigationDestination(
      icon: Icon(Icons.medication_outlined),
      selectedIcon: Icon(Icons.medication_rounded),
      label: 'Obat',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline_rounded),
      selectedIcon: Icon(Icons.person_rounded),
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
    return PopScope(
      // Tombol kembali Android di tab selain Beranda → pindah ke Beranda dulu.
      canPop: isFirstTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onSelect(0);
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onSelect,
          destinations: _destinations,
        ),
      ),
    );
  }
}
