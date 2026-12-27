import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../services/api_client.dart';
import '../../widgets/ui_helpers.dart';

class StaffTab extends StatefulWidget {
  const StaffTab({super.key});

  @override
  State<StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends State<StaffTab> {
  final _api = ApiClient.instance;
  List<AppUser> _staff = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _api.get('/staff');
      _staff = (data['staff'] as List)
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addStaff() async {
    final nameC = TextEditingController();
    final emailC = TextEditingController();
    final passC = TextEditingController();
    var role = UserRole.service;
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Add staff account', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                SegmentedButton<UserRole>(
                  segments: const [
                    ButtonSegment(value: UserRole.service, label: Text('Service'), icon: Icon(Icons.room_service)),
                    ButtonSegment(value: UserRole.kitchen, label: Text('Kitchen'), icon: Icon(Icons.soup_kitchen)),
                  ],
                  selected: {role},
                  onSelectionChanged: (s) => setSheet(() => role = s.first),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: nameC,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: emailC,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email (used to log in)'),
                  validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: passC,
                  decoration: const InputDecoration(labelText: 'Password (min 6 characters)'),
                  validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
                  },
                  child: const Text('Create account'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    if (saved != true || !mounted) return;

    final ok = await guarded(context, () async {
      await _api.post('/staff', {
        'name': nameC.text.trim(),
        'email': emailC.text.trim(),
        'password': passC.text,
        'role': role.name,
      });
    });
    if (ok) await _load();
  }

  Future<void> _resetPassword(AppUser u) async {
    final c = TextEditingController();
    final pass = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New password for ${u.name}'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(labelText: 'New password (min 6)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 40)),
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (pass == null || !mounted) return;
    final ok = await guarded(context, () async {
      await _api.patch('/staff/${u.id}', {'password': pass});
    });
    if (ok && mounted) showSnack(context, 'Password updated.');
  }

  Future<void> _setActive(AppUser u, bool active) async {
    final ok = await guarded(context, () async {
      await _api.patch('/staff/${u.id}', {'active': active});
    });
    if (ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = ErrorRetry(message: _error!, onRetry: _load);
    } else if (_staff.isEmpty) {
      body = const Center(child: Text('No staff yet. Tap + to create a waiter or kitchen account.'));
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            for (final u in _staff)
              ListTile(
                leading: CircleAvatar(
                  child: Icon(u.role == UserRole.kitchen ? Icons.soup_kitchen : Icons.room_service),
                ),
                title: Text(u.name),
                subtitle: Text('${u.role.label} · ${u.email}${u.active ? '' : ' · DISABLED'}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: 'Reset password',
                    icon: const Icon(Icons.key),
                    onPressed: () => _resetPassword(u),
                  ),
                  Tooltip(
                    message: 'Active',
                    child: Switch(value: u.active, onChanged: (v) => _setActive(u, v)),
                  ),
                ]),
              ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addStaff,
        icon: const Icon(Icons.person_add),
        label: const Text('Add staff'),
      ),
    );
  }
}
