import 'package:flutter/material.dart';

import '../../models/menu_item.dart';
import '../../services/menu_store.dart';
import '../../widgets/role_scaffold.dart';
import '../../widgets/ui_helpers.dart';

class KitchenHome extends StatefulWidget {
  const KitchenHome({super.key});

  @override
  State<KitchenHome> createState() => _KitchenHomeState();
}

class _KitchenHomeState extends State<KitchenHome> {
  final MenuStore _menu = MenuStore();

  @override
  void initState() {
    super.initState();
    _menu.addListener(() => mounted ? setState(() {}) : null);
    _menu.load();
  }

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_menu.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_menu.error != null) {
      body = ErrorRetry(message: _menu.error!, onRetry: _menu.load);
    } else {
      body = RefreshIndicator(
        onRefresh: _menu.load,
        child: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Incoming orders appear here in the next part. '
                  'For now: switch a dish on when it runs out.'),
            ),
            for (final MenuItem i in _menu.items)
              SwitchListTile(
                title: Text(i.name),
                subtitle: Text(i.category),
                secondary: Icon(i.soldOut ? Icons.block : Icons.check_circle_outline),
                value: i.soldOut,
                onChanged: (v) => guarded(context, () => _menu.setSoldOut(i.id, v)),
              ),
          ],
        ),
      );
    }
    return RoleScaffold(title: 'MesaTrack · Kitchen', body: body);
  }
}
