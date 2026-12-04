import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:go_router/go_router.dart';

class Helpers {
  static void showToast(String msg, {bool isError = false}) {
    if (isError) {
      Toaster.error(msg);
    } else {
      Toaster.success(msg);
    }
  }

  static void showLogoutDialog(BuildContext context, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(onPressed: () => ctx.pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              ctx.pop();
              onConfirm();
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}