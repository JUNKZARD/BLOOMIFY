import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../ui/screens/catalog_screen.dart';
import '../ui/screens/create_order_screen.dart';
import '../ui/screens/dashboard_screen.dart';
import '../ui/screens/important_dates_screen.dart';
import '../ui/screens/inventory_screen.dart';
import '../ui/screens/order_detail_screen.dart';
import '../ui/screens/orders_screen.dart';
import '../ui/screens/reports_screen.dart';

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
          GoRoute(
            path: '/orders',
            builder: (context, state) => const OrdersScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const ReportsScreen(),
          ),
          GoRoute(
            path: '/important-dates',
            builder: (context, state) => const ImportantDatesScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/orders/new',
        builder: (context, state) => const CreateOrderScreen(),
      ),
      GoRoute(
        path: '/orders/:id',
        builder: (context, state) {
          final orderId = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return OrderDetailScreen(orderId: orderId);
        },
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
    '/orders' => 3,
    '/reports' => 4,
    '/important-dates' => 5,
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
            case 3:
              context.go('/orders');
            case 4:
              context.go('/reports');
            case 5:
              context.go('/important-dates');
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
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Pesanan',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Laporan',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_active_outlined),
            selectedIcon: Icon(Icons.notifications_active),
            label: 'Pengingat',
          ),
        ],
      ),
    );
  }
}
