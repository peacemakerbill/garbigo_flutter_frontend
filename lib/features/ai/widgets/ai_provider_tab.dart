import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/ai/data/ai_studio_repository.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/ai/providers/ai_studio_provider.dart';
import 'package:garbigo_frontend/features/ai/widgets/ai_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The administrator's Model provider screen: which AI company answers, which of them are ready, a one message check of
/// each (with how long the first words took), and a picker for the model name from the provider's own live list. Keys
/// are read from the server environment and are never shown here.
class AiProviderTab extends ConsumerStatefulWidget {
  const AiProviderTab({super.key});

  @override
  ConsumerState<AiProviderTab> createState() => _AiProviderTabState();
}

class _AiProviderTabState extends ConsumerState<AiProviderTab> {
  AiLlmOverview? _overview;
  String? _error;
  bool _loading = true;
  String? _busy;
  final Map<String, AiLlmTest> _tests = {};
  final Set<String> _testing = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  AiStudioRepository get _repo => ref.read(aiStudioRepositoryProvider);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final overview = await _repo.llmOverview();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = aiProblem(e);
      });
    }
  }

  /// Saves one setting through the ordinary administrator settings, so it is checked and kept like any other.
  Future<void> _save(String busyId, String key, Object? value, String done) async {
    setState(() => _busy = busyId);
    final problem = await ref.read(aiAdminProvider.notifier).save({key: value});
    if (!mounted) return;
    setState(() => _busy = null);
    if (problem != null) {
      Toaster.error(problem);
      return;
    }
    Toaster.success(done);
    await _load();
  }

  Future<void> _test(AiLlmProvider provider) async {
    setState(() => _testing.add(provider.id));
    AiLlmTest result;
    try {
      result = await _repo.llmTest(provider.id);
    } catch (e) {
      result = AiLlmTest(ok: false, message: aiProblem(e));
    }
    if (!mounted) return;
    setState(() {
      _testing.remove(provider.id);
      _tests[provider.id] = result;
    });
  }

  Future<void> _pickModel(AiLlmProvider provider) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _ModelSheet(provider: provider),
    );
    if (chosen == null || !mounted) return;
    // An empty name puts the provider back on its default model.
    await _save(provider.id, 'model.${provider.id}Model', chosen,
        chosen.isEmpty ? '${provider.label} is back on its default model.' : '${provider.label} will use $chosen.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final overview = _overview;
    if (_loading && overview == null) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator()));
    }
    if (overview == null) {
      return AiPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_error ?? 'The providers could not be read.', style: TextStyle(color: p.textStrong)),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh, size: 18), label: const Text('Try again')),
          ],
        ),
      );
    }
    final active = overview.activeProvider;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AiPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Who answers', style: TextStyle(color: p.textStrong, fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                active == null ? 'No provider is chosen.' : 'Now using ${active.label} with ${overview.activeModel}.',
                style: TextStyle(color: p.textStrong, fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 8),
              Text(
                'Press Use this provider to switch. It applies within seconds and needs no restart. The keys live in the server '
                'environment and are never shown or stored here. Press Test to send one short message and see how quickly the '
                'first words come back. Smaller, non reasoning models answer fastest.',
                style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.45),
              ),
              if (overview.fallback != null) ...[
                const SizedBox(height: 8),
                Text(
                  'If ${active?.label ?? 'the main provider'} is busy or refuses, ${_label(overview, overview.fallback!)} answers instead.',
                  style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.45),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final provider in overview.providers) ...[
          _card(context, provider),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  String _label(AiLlmOverview overview, String id) {
    for (final p in overview.providers) {
      if (p.id == id) return p.label;
    }
    return id;
  }

  Widget _card(BuildContext context, AiLlmProvider provider) {
    final p = context.palette;
    final testing = _testing.contains(provider.id);
    final saving = _busy == provider.id;
    final test = _tests[provider.id];
    return AiPanel(
      accent: provider.active ? p.primary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  provider.label,
                  style: TextStyle(color: p.textStrong, fontSize: 15.5, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (provider.active) AiPill('In use', color: p.primary, icon: Icons.check_circle_outline),
                  if (provider.fallback) AiPill('Fallback', color: p.secondary, icon: Icons.shield_outlined),
                  AiPill(provider.configured ? 'Ready' : 'No key', color: provider.configured ? p.success : p.warning),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          _row(p, 'Model', provider.model.isEmpty ? 'Not set' : provider.model),
          if (provider.baseUrl.isNotEmpty) _row(p, 'Address', provider.baseUrl),
          _row(p, 'Key', provider.configured ? '${provider.keyEnv} is set' : 'Set ${provider.keyEnv} on the server'),
          if (provider.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(provider.note, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: (provider.active || !provider.configured || _busy != null)
                    ? null
                    : () => _save(provider.id, 'model.provider', provider.id, '${provider.label} is now answering.'),
                icon: saving
                    ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                    : const Icon(Icons.swap_horiz, size: 18),
                label: Text(provider.active ? 'In use' : 'Use this provider'),
              ),
              OutlinedButton.icon(
                onPressed: testing ? null : () => _test(provider),
                icon: testing
                    ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.primary))
                    : const Icon(Icons.bolt, size: 18),
                label: const Text('Test'),
              ),
              OutlinedButton.icon(
                onPressed: provider.configured && _busy == null ? () => _pickModel(provider) : null,
                icon: const Icon(Icons.list_alt, size: 18),
                label: const Text('Pick a model'),
              ),
              if (!provider.active)
                TextButton(
                  onPressed: (!provider.configured && !provider.fallback) || _busy != null
                      ? null
                      : () => _save(
                            provider.id,
                            'model.fallbackProvider',
                            provider.fallback ? 'none' : provider.id,
                            provider.fallback ? 'The fallback is off.' : '${provider.label} is the fallback.',
                          ),
                  child: Text(provider.fallback ? 'Remove fallback' : 'Use as fallback'),
                ),
            ],
          ),
          if (test != null) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(test.ok ? Icons.check_circle_outline : Icons.error_outline, size: 18, color: test.ok ? p.success : p.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(test.message, style: TextStyle(color: p.textStrong, fontSize: 13, height: 1.4)),
                      if (!test.ok && test.detail.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(test.detail, style: TextStyle(color: p.textMuted, fontSize: 12, height: 1.35)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(GarbigoPalette p, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 72, child: Text(label, style: TextStyle(color: p.textMuted, fontSize: 13))),
            Expanded(child: Text(value, style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600))),
          ],
        ),
      );
}

/// Lets the administrator pick a model name from the provider's live list, from the suggestions, or type one. Closes with
/// the chosen name, or an empty text for "use the default".
class _ModelSheet extends ConsumerStatefulWidget {
  const _ModelSheet({required this.provider});

  final AiLlmProvider provider;

  @override
  ConsumerState<_ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends ConsumerState<_ModelSheet> {
  final TextEditingController _typed = TextEditingController();
  List<String> _live = const [];
  String? _problem;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _typed.text = widget.provider.model;
    _fetch();
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    try {
      final result = await ref.read(aiStudioRepositoryProvider).llmModels(widget.provider.id);
      if (!mounted) return;
      setState(() {
        _live = result.models;
        _problem = result.error;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _problem = aiProblem(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final provider = widget.provider;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Model for ${provider.label}',
                style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: p.displayFont),
              ),
              const SizedBox(height: 4),
              Text(
                'The list comes from ${provider.label} right now, so a name picked here exists. Model names change often.',
                style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _typed,
                      decoration: const InputDecoration(hintText: 'Type a model name', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _typed.text.trim()),
                    child: const Text('Use'),
                  ),
                ],
              ),
              if (provider.suggested.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Suggested', style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final m in provider.suggested)
                      ActionChip(label: Text(m), onPressed: () => Navigator.pop(context, m)),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Text('Offered by ${provider.label}', style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Flexible(
                child: _loading
                    ? const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator()))
                    : (_live.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(_problem ?? 'The provider returned no models.', style: TextStyle(color: p.textMuted, fontSize: 13)),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: _live.length,
                            itemBuilder: (context, i) {
                              final name = _live[i];
                              final current = name == provider.model;
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(name, style: TextStyle(color: p.textStrong, fontWeight: current ? FontWeight.w700 : FontWeight.w500)),
                                trailing: current ? Icon(Icons.check, color: p.primary, size: 18) : null,
                                onTap: () => Navigator.pop(context, name),
                              );
                            },
                          )),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context, ''),
                  child: Text('Use the default (${provider.defaultModel.isEmpty ? 'none' : provider.defaultModel})'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
