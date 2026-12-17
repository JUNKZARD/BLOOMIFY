import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'router/app_router.dart';
import 'ui/theme/bloomify_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: BloomifyApp()));
}

class BloomifyApp extends StatefulWidget {
  const BloomifyApp({super.key, this.router});

  final GoRouter? router;

  @override
  State<BloomifyApp> createState() => _BloomifyAppState();
}

class _BloomifyAppState extends State<BloomifyApp> {
  late final GoRouter _router = widget.router ?? createBloomifyRouter();

  @override
  void dispose() {
    if (widget.router == null) {
      _router.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Bloomify',
      debugShowCheckedModeBanner: false,
      theme: BloomifyTheme.light,
      routerConfig: _router,
    );
  }
}
