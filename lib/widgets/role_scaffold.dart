import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import 'ui_helpers.dart';

/// Shared app bar (title, role, sign-out) used by the owner, service and
/// kitchen home screens.
class RoleScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget? floatingActionButton;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  final Widget? bottomBar;

  const RoleScaffold({
    this.bottomBar,
    super.key,
    required this.title,
    required this.body,
    this.floatingActionButton,
    this.actions = const [],
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.user;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            if (user != null)
              Text(
                '${user.name} · ${user.role.label}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
              ),
          ],
        ),
        actions: [
          ...actions,
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              if (await confirm(context, 'Sign out?',
                  'You will need to log in again.')) {
                await auth.signOut();
              }
            },
          ),
        ],
        bottom: bottom,
      ),
      body: body,
      bottomNavigationBar: bottomBar,
      floatingActionButton: floatingActionButton,
    );
  }
}

/// Temporary body until each role's real screens are added in later parts.
class ComingSoon extends StatelessWidget {
  final IconData icon;
  final String text;
  const ComingSoon({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Thumb-reachable bottom bar that drives the surrounding tab controller.
class TabNavBar extends StatelessWidget {
  final List<NavigationDestination> destinations;
  const TabNavBar(this.destinations, {super.key});

  @override
  Widget build(BuildContext context) {
    final tabs = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: tabs,
      builder: (_, _) => NavigationBar(
        selectedIndex: tabs.index,
        onDestinationSelected: tabs.animateTo,
        destinations: destinations,
      ),
    );
  }
}
