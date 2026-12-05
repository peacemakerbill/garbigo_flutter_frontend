import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/theme/appearance.dart';
import 'package:garbigo_frontend/core/theme/garbigo_theme.dart';
import 'package:garbigo_frontend/core/theme/theme_controller.dart';
import 'package:garbigo_frontend/core/ui/app_scope.dart';
import 'package:garbigo_frontend/core/widgets/animated_backdrop.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_splash.dart';
import 'package:garbigo_frontend/features/calls/call_host.dart';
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
    ProviderScope(
      // Riverpod 3 retries a failing provider up to ten times by default. The app already shows its own retry buttons,
      // so a failed request is reported at once, as it was before.
      retry: (retryCount, error) => null,
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  Timer? _intro;

  // The launch animation plays on every cold start, then the app opens as soon as the saved sign in has been checked.
  bool _introDone = false;

  @override
  void initState() {
    super.initState();
    final reduce = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    _intro = Timer(
      Duration(milliseconds: reduce ? 900 : (splashIntroSeconds * 1000).round()),
      () {
        if (mounted) setState(() => _introDone = true);
      },
    );
  }

  @override
  void dispose() {
    _intro?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.read(routerProvider);
    final authState = ref.watch(authProvider);
    // The colour theme with the chosen font laid over it.
    final palette = ref.watch(appearanceProvider).apply(ref.watch(themeControllerProvider));
    final theme = GarbigoTheme.build(palette);

    if (authState.isRestoring || !_introDone) {
      return MaterialApp(
        title: 'Garbigo',
        debugShowCheckedModeBanner: false,
        theme: theme,
        // The browser may open on a saved address such as /signin. The launch screen has no routes, so it always starts
        // at the root, and the real router takes over for the address once the intro is done.
        initialRoute: '/',
        home: Scaffold(
          backgroundColor: splashDeep,
          body: GarbigoSplash(
            // Tapping skips the intro. The app still waits for the saved sign in to be checked.
            onSkip: () => setState(() => _introDone = true),
          ),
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
        return AppScope(
          // Calls ring and open over whatever the person is looking at, so the host sits above the whole app.
          child: CallHost(
            child: AnimatedBackdrop(
              palette: palette,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}
