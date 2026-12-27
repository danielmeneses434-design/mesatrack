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
        bottomBar: const TabNavBar([
          NavigationDestination(icon: Icon(Icons.restaurant_menu), label: 'Menu'),
          NavigationDestination(icon: Icon(Icons.groups), label: 'Staff'),
          NavigationDestination(icon: Icon(Icons.calculate), label: 'Costs'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Sales'),
        ]),
        body: const TabBarView(
          children: [MenuTab(), StaffTab(), CostsTab(), SalesTab()],
        ),
      ),
    );
  }
}
