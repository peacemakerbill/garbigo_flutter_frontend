import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/profile/widgets/profile_body.dart';

/// The profile as a full page, for links that open /profile directly. Inside the workspace the same content sits under
/// the Account menu.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  void _backToWorkspace(BuildContext context, WidgetRef ref) {
    final role = ref.read(authProvider).role?.toUpperCase() ?? 'CLIENT';
    switch (role) {
      case 'ADMIN':
        context.go('/admin/dashboard');
      case 'COLLECTOR':
        context.go('/dashboard/collector');
      case 'OPERATIONS':
        context.go('/dashboard/operations');
      case 'FINANCE':
        context.go('/dashboard/finance');
      case 'SUPPORT':
        context.go('/dashboard/support');
      default:
        context.go('/dashboard/client');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My profile'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _backToWorkspace(context, ref),
        ),
        actions: const [BrandBadge.appBar(inverse: true)],
      ),
      body: const ProfileBody(),
    );
  }
}
