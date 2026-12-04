import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/theme/garbigo_theme.dart';
import 'package:garbigo_frontend/core/theme/theme_controller.dart';
import 'package:garbigo_frontend/core/widgets/animated_backdrop.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:garbigo_frontend/routing/app_router.dart';
import 'package:garbigo_frontend/routing/router_notifier.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.read(routerNotifierProvider);
  return AppRouter.createRouter(notifier);
}, dependencies: [routerNotifierProvider]);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  runApp(
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.read(routerProvider);
    final authState = ref.watch(authProvider);
    final palette = ref.watch(themeControllerProvider);
    final theme = GarbigoTheme.build(palette);

    if (authState.isRestoring) {
      return MaterialApp(
        title: 'Garbigo',
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: AnimatedBackdrop(
          palette: palette,
          child: const Scaffold(body: _RestoringSession()),
        ),
      );
    }

    return MaterialApp.router(
      title: 'Garbigo',
      theme: theme,
      themeMode: ThemeMode.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return AnimatedBackdrop(
          palette: palette,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

/// Shown while the saved sign in is checked. It scrolls and shrinks, so it can never overflow whatever the window.
class _RestoringSession extends StatelessWidget {
  const _RestoringSession();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, box) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const GarbigoLoader(size: 96),
                  const SizedBox(height: 22),
                  Text(
                    'Garbigo',
                    style: TextStyle(
                      fontFamily: p.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 26,
                      color: p.textStrong,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 120,
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: p.primary,
                      backgroundColor: p.outline,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Restoring your session',
                    style: TextStyle(color: p.textMuted, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
