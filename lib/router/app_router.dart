import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../ui/screens/catalog_screen.dart';
import '../ui/screens/dashboard_screen.dart';
import '../ui/screens/inventory_screen.dart';

GoRouter createBloomifyRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          return _BloomifyShell(location: state.uri.path, child: child);
        },
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/inventory',
            builder: (context, state) => const InventoryScreen(),
          ),
          GoRoute(
            path: '/catalog',
            builder: (context, state) => const CatalogScreen(),
          ),
        ],
      ),
    ],
  );
}

class _BloomifyShell extends StatelessWidget {
  const _BloomifyShell({required this.location, required this.child});

  final String location;
  final Widget child;

  int get _selectedIndex => switch (location) {
    '/inventory' => 1,
    '/catalog' => 2,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/');
            case 1:
              context.go('/inventory');
            case 2:
              context.go('/catalog');
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_florist_outlined),
            selectedIcon: Icon(Icons.local_florist),
            label: 'Inventori',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Katalog',
          ),
        ],
      ),
    );
  }
}
