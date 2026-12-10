import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/telegram_auth.dart';

final _router = GoRouter(
  routes: [
    ShellRoute(
      builder: (context, state, child) =>
          _AppShell(location: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const _Page(
            title: 'Home',
            message: 'Your ledger will appear here.',
            showConnect: true,
          ),
        ),
        GoRoute(
          path: '/transactions',
          builder: (context, state) => const _Page(
            title: 'Transactions',
            message: 'No transactions yet.',
          ),
        ),
        GoRoute(
          path: '/accounts',
          builder: (context, state) => const _Page(
            title: 'Accounts',
            message: 'Your accounts will appear here.',
          ),
        ),
        GoRoute(
          path: '/connect',
          builder: (context, state) => const ConnectTelegramScreen(),
        ),
      ],
    ),
  ],
);

class TelegExManApp extends StatelessWidget {
  const TelegExManApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2356E0);
    return MaterialApp.router(
      title: 'telegExMan',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
          surface: const Color(0xFFFFFFFF),
        ),
        scaffoldBackgroundColor: const Color(0xFFF6F7F9),
        dividerColor: const Color(0xFFE1E4E9),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF8FA9FF),
          brightness: Brightness.dark,
          surface: const Color(0xFF181B20),
        ),
        scaffoldBackgroundColor: const Color(0xFF111317),
        dividerColor: const Color(0xFF2B3038),
      ),
      routerConfig: _router,
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final selectedIndex = switch (location) {
      '/transactions' => 1,
      '/accounts' => 2,
      _ => 0,
    };
    return Scaffold(
      body: SafeArea(child: child),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          context.go(switch (index) {
            1 => '/transactions',
            2 => '/accounts',
            _ => '/',
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Accounts',
          ),
        ],
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.title,
    required this.message,
    this.showConnect = false,
  });

  final String title;
  final String message;
  final bool showConnect;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: Theme.of(context).textTheme.bodyLarge),
            if (showConnect) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => context.go('/connect'),
                icon: const Icon(Icons.send_outlined),
                label: const Text('Connect Telegram'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
