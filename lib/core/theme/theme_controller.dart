import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

class ThemeController extends StateNotifier<GarbigoPalette> {
  ThemeController() : super(GarbigoPalettes.byId(GarbigoPalettes.defaultId)) {
    _restore();
  }

  static const String _storageKey = 'garbigo.theme.id';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);
      if (saved != null && mounted) {
        state = GarbigoPalettes.byId(saved);
      }
    } catch (_) {}
  }

  Future<void> select(String id) async {
    state = GarbigoPalettes.byId(id);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, state.id);
    } catch (_) {}
  }

  Future<void> cycle() => select(GarbigoPalettes.next(state).id);
}

final themeControllerProvider =
    StateNotifierProvider<ThemeController, GarbigoPalette>(
  (ref) => ThemeController(),
);
