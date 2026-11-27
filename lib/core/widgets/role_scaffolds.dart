import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../app/routes.dart';

class OwnerScaffold extends StatelessWidget {
  const OwnerScaffold(
      {super.key,
      required this.title,
      required this.body,
      this.actions,
      this.floatingActionButton,
      this.index = 0});
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final int index;
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: Navigator.canPop(context),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: title.isEmpty
            ? null
            : AppBar(
                title: Text(title,
                    style: GoogleFonts.chewy(
                        fontSize: 22,
                        letterSpacing: 0.5,
                        color: const Color(0xFF0F2646))),
                actions: actions),
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: SafeArea(
          child: Container(
            height: 64,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFF0F0F0))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(context, 0, Icons.home, Icons.home_outlined,
                    'Beranda', AppRoutes.ownerHome),
                _buildNavItem(context, 1, Icons.pets, Icons.pets_outlined,
                    'Anabul', AppRoutes.ownerPets),
                _buildNavItem(
                    context,
                    2,
                    Icons.chat_bubble,
                    Icons.chat_bubble_outline,
                    'Pesan',
                    AppRoutes.ownerConsultations),
                _buildNavItem(context, 3, Icons.settings, Icons.settings_outlined,
                    'Pengaturan', AppRoutes.ownerProfile),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, int itemIndex, IconData activeIcon,
      IconData inactiveIcon, String label, String route) {
    final isSelected = index == itemIndex;
    final color =
        isSelected ? const Color(0xFF45A5C7) : const Color(0xFFB0C4D9);
    return Expanded(
      child: InkWell(
        onTap: () {
          if (!isSelected) {
            Navigator.pushNamedAndRemoveUntil(context, route, (r) => false);
          }
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isSelected ? activeIcon : inactiveIcon,
                color: color, size: 24),
            const SizedBox(height: 4),
            Text(label,
                style: GoogleFonts.chewy(
                    color: color,
                    fontSize: 12,
                    letterSpacing: 0.5)),
          ],
        ),
      ),
    );
  }
}

class DoctorScaffold extends StatelessWidget {
  const DoctorScaffold(
      {super.key, required this.title, required this.body, this.index = 0});
  final String title;
  final Widget body;
  final int index;
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: Navigator.canPop(context),
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) SystemNavigator.pop();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w800))),
        body: body,
        bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) {
              final route = [
                AppRoutes.doctorHome,
                AppRoutes.doctorPatients,
                AppRoutes.doctorSchedule,
                AppRoutes.doctorConsultations,
                AppRoutes.doctorSettings
              ][i];
              if (ModalRoute.of(context)?.settings.name != route) {
                Navigator.pushNamedAndRemoveUntil(context, route, (r) => false);
              }
            },
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Beranda'),
              NavigationDestination(
                  icon: Icon(Icons.pets_outlined),
                  selectedIcon: Icon(Icons.pets),
                  label: 'Pasien'),
              NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: 'Jadwal'),
              NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline),
                  selectedIcon: Icon(Icons.chat_bubble),
                  label: 'Konsultasi'),
              NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Pengaturan'),
            ]),
      ));
}

class AdminScaffold extends StatelessWidget {
  const AdminScaffold(
      {super.key, required this.title, required this.body, this.index = 0});
  final String title;
  final Widget body;
  final int index;
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: Navigator.canPop(context),
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) SystemNavigator.pop();
        },
        child: Scaffold(
          appBar: title.isEmpty
              ? null
            : AppBar(
                title: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800))),
        body: body,
        bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) {
              final route = [
                AppRoutes.adminHome,
                AppRoutes.adminUsers,
                AppRoutes.adminPatients,
                AppRoutes.adminConsultations,
                AppRoutes.adminReports,
                AppRoutes.adminSettings
              ][i];
              if (ModalRoute.of(context)?.settings.name != route) {
                Navigator.pushNamedAndRemoveUntil(context, route, (r) => false);
              }
            },
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
              NavigationDestination(
                  icon: Icon(Icons.people_alt_outlined), label: 'Pengguna'),
              NavigationDestination(icon: Icon(Icons.pets), label: 'Pasien'),
              NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline), label: 'Konsultasi'),
              NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined), label: 'Laporan'),
              NavigationDestination(
                  icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
            ]),
      ));
}
