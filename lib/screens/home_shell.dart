import 'package:flutter/material.dart';
import 'routers_screen.dart';
import 'router_workspace_screen.dart';
import 'batches_screen.dart';
import 'template_settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      RoutersScreen(
        onLoggedInOpenWorkspace: () => setState(() => _currentIndex = 1),
      ),
      RouterWorkspaceScreen(
        onBackToRouters: () => setState(() => _currentIndex = 0),
      ),
      const BatchesScreen(),
      const TemplateSettingsScreen(),
    ];

    return Scaffold(
      body: screens[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.router_outlined),
            selectedIcon: Icon(Icons.router),
            label: 'الراوترات',
          ),
          NavigationDestination(
            icon: Icon(Icons.print_outlined),
            selectedIcon: Icon(Icons.print),
            label: 'الأجهزة والطباعة',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'الدفعات',
          ),
          NavigationDestination(
            icon: Icon(Icons.palette_outlined),
            selectedIcon: Icon(Icons.palette),
            label: 'القالب',
          ),
        ],
      ),
    );
  }
}
