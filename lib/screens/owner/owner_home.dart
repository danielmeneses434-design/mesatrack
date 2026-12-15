import 'package:flutter/material.dart';

import '../../widgets/role_scaffold.dart';
import 'menu_tab.dart';
import 'staff_tab.dart';

class OwnerHome extends StatelessWidget {
  const OwnerHome({super.key});

  @override
  Widget build(BuildContext context) {
    // Later parts add more tabs here (Costs, Sales).
    return DefaultTabController(
      length: 2,
      child: RoleScaffold(
        title: 'MesaTrack',
        bottom: TabBar(
          labelColor: Theme.of(context).colorScheme.onPrimary,
          unselectedLabelColor:
              Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.7),
          indicatorColor: Theme.of(context).colorScheme.onPrimary,
          tabs: const [
            Tab(icon: Icon(Icons.restaurant_menu), text: 'Menu'),
            Tab(icon: Icon(Icons.groups), text: 'Staff'),
          ],
        ),
        body: const TabBarView(children: [MenuTab(), StaffTab()]),
      ),
    );
  }
}
