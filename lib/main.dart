import 'package:flutter/material.dart';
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

const List<String> kThemedRoutePrefixes = <String>[
  '/signin',
  '/wallet',
  '/dashboard',
  '/admin',
];

bool isThemedRoute(String path) {
  for (final prefix in kThemedRoutePrefixes) {
    if (path == prefix || path.startsWith('$prefix/')) return true;
  }
  return false;
}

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

    if (authState.isRestoring) {
      return MaterialApp(
        title: 'Garbigo',
        debugShowCheckedModeBanner: false,
        theme: GarbigoTheme.build(palette),
        home: AnimatedBackdrop(
          palette: palette,
          child: const Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GarbigoMark(size: 120),
                  SizedBox(height: 20),
                  Text(
                    'Restoring session',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return MaterialApp.router(
      title: 'Garbigo',
      theme: GarbigoTheme.build(palette),
      themeMode: ThemeMode.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final content = child ?? const SizedBox.shrink();
        return ListenableBuilder(
          listenable: router.routerDelegate,
          builder: (context, _) {
            final path = router.routerDelegate.currentConfiguration.uri.path;
            final GarbigoPalette effective =
                isThemedRoute(path) ? palette : palette.legacyLight();
            return AnimatedBackdrop(
              palette: palette,
              child: Theme(
                data: GarbigoTheme.build(effective),
                child: content,
              ),
            );
          },
        );
      },
    );
  }
}
