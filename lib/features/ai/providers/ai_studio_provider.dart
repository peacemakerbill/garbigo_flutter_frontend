import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:garbigo_frontend/features/ai/data/ai_studio_repository.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';

/// The signed in person's own settings. The chat reads from it (for example, whether Enter sends), and the settings
/// screen edits it.
class AiStudioState {
  const AiStudioState({this.view, this.loading = true, this.saving = false, this.error});

  final AiSettingsView? view;
  final bool loading;
  final bool saving;
  final String? error;

  bool flag(String key, {required bool fallback}) => view?.flag(key, fallback: fallback) ?? fallback;
  String text(String key, {String fallback = ''}) => view?.text(key, fallback: fallback) ?? fallback;

  AiStudioState copyWith({AiSettingsView? view, bool? loading, bool? saving, String? error, bool clearError = false}) {
    return AiStudioState(
      view: view ?? this.view,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AiStudioNotifier extends StateNotifier<AiStudioState> {
  AiStudioNotifier(this._ref) : super(const AiStudioState()) {
    load();
  }

  final Ref _ref;

  AiStudioRepository get _repo => _ref.read(aiStudioRepositoryProvider);

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final view = await _repo.settings();
      state = state.copyWith(view: view, loading: false);
    } catch (e) {
      state = state.copyWith(loading: false, error: aiProblem(e));
    }
  }

  /// Saves the changes. A null value goes back to the default. Returns the problem, or null when it worked.
  Future<String?> save(Map<String, dynamic> changes) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final view = await _repo.saveSettings(changes);
      state = state.copyWith(view: view, saving: false);
      return null;
    } catch (e) {
      final problem = aiProblem(e);
      state = state.copyWith(saving: false, error: problem);
      return problem;
    }
  }

  Future<String?> reset() async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final view = await _repo.resetSettings();
      state = state.copyWith(view: view, saving: false);
      return null;
    } catch (e) {
      final problem = aiProblem(e);
      state = state.copyWith(saving: false, error: problem);
      return problem;
    }
  }
}

final aiStudioProvider = StateNotifierProvider<AiStudioNotifier, AiStudioState>((ref) => AiStudioNotifier(ref));

/// The administrator's view: every setting, the mail account, the tools and the email log.
class AiAdminState {
  const AiAdminState({
    this.view,
    this.tools = const [],
    this.emails = const [],
    this.loading = true,
    this.saving = false,
    this.error,
  });

  final AiSettingsView? view;
  final List<AiAdminTool> tools;
  final List<AiEmailRow> emails;
  final bool loading;
  final bool saving;
  final String? error;

  AiAdminState copyWith({
    AiSettingsView? view,
    List<AiAdminTool>? tools,
    List<AiEmailRow>? emails,
    bool? loading,
    bool? saving,
    String? error,
    bool clearError = false,
  }) {
    return AiAdminState(
      view: view ?? this.view,
      tools: tools ?? this.tools,
      emails: emails ?? this.emails,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// How a test email went.
class AiTestResult {
  const AiTestResult(this.ok, this.message);

  final bool ok;
  final String message;
}

class AiAdminNotifier extends StateNotifier<AiAdminState> {
  AiAdminNotifier(this._ref) : super(const AiAdminState()) {
    load();
  }

  final Ref _ref;

  AiStudioRepository get _repo => _ref.read(aiStudioRepositoryProvider);

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final view = await _repo.adminSettings();
      state = state.copyWith(view: view, loading: false);
    } catch (e) {
      state = state.copyWith(loading: false, error: aiProblem(e));
      return;
    }
    // The tool list and the email log only add detail. If they fail the settings still work.
    try {
      final tools = await _repo.adminTools();
      state = state.copyWith(tools: tools);
    } catch (_) {}
    await loadEmails();
  }

  Future<void> loadEmails() async {
    try {
      final rows = await _repo.emails();
      state = state.copyWith(emails: rows);
    } catch (_) {}
  }

  Future<String?> save(Map<String, dynamic> changes) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final view = await _repo.saveAdmin(changes);
      state = state.copyWith(view: view, saving: false);
      _refreshTools();
      return null;
    } catch (e) {
      final problem = aiProblem(e);
      state = state.copyWith(saving: false, error: problem);
      return problem;
    }
  }

  Future<String?> resetAll() async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final view = await _repo.resetAdmin();
      state = state.copyWith(view: view, saving: false);
      _refreshTools();
      return null;
    } catch (e) {
      final problem = aiProblem(e);
      state = state.copyWith(saving: false, error: problem);
      return problem;
    }
  }

  Future<void> _refreshTools() async {
    try {
      state = state.copyWith(tools: await _repo.adminTools());
    } catch (_) {}
  }

  /// Sends a test email. Returns the sentence to show, and whether it worked.
  Future<AiTestResult> sendTest(String? to) async {
    try {
      final message = await _repo.sendTestEmail(to);
      await loadEmails();
      return AiTestResult(true, message);
    } catch (e) {
      await loadEmails();
      return AiTestResult(false, aiProblem(e));
    }
  }
}

final aiAdminProvider = StateNotifierProvider<AiAdminNotifier, AiAdminState>((ref) => AiAdminNotifier(ref));
