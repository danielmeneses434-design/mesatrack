import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import 'auth/login_screen.dart';
import 'kitchen/kitchen_home.dart';
import 'owner/owner_home.dart';
import 'service/service_home.dart';

/// Decides which screen to show: login, or the home for the user's role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    switch (auth.status) {
      case AuthStatus.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.signedOut:
        return const LoginScreen();
      case AuthStatus.noProfile:
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Your account has no role yet. Ask the owner to set it up.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: auth.signOut,
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        );
      case AuthStatus.signedIn:
        switch (auth.user!.role) {
          case UserRole.owner:
            return const OwnerHome();
          case UserRole.service:
            return const ServiceHome();
          case UserRole.kitchen:
            return const KitchenHome();
        }
    }
  }
}
