import 'package:flutter/material.dart';

import '../../widgets/role_scaffold.dart';
import 'costs_tab.dart';
import 'menu_tab.dart';
import 'sales_tab.dart';
import 'staff_tab.dart';

class OwnerHome extends StatelessWidget {
  const OwnerHome({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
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
            Tab(icon: Icon(Icons.calculate), text: 'Costs'),
            Tab(icon: Icon(Icons.bar_chart), text: 'Sales'),
          ],
        ),
        body: const TabBarView(
          children: [MenuTab(), StaffTab(), CostsTab(), SalesTab()],
        ),
      ),
    );
  }
}
