import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/applications/application_kit.dart';
import 'package:garbigo_frontend/features/applications/application_wizard_page.dart';
import 'package:garbigo_frontend/features/applications/collector_hero.dart';
import 'package:garbigo_frontend/features/applications/identity_check_card.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// "Become a collector" on the client dashboard. With no application it explains the road and starts one. With one it
/// shows where it stands, what to do next, the note from the team and the full history.
class MyApplicationPage extends ConsumerStatefulWidget {
  const MyApplicationPage({super.key});

  @override
  ConsumerState<MyApplicationPage> createState() => _MyApplicationPageState();
}

class _MyApplicationPageState extends ConsumerState<MyApplicationPage> {
  Json? _mine;
  Json? _options;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Json get _application => obj(_mine?['application']);

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = _mine == null;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        getRaw(ref, rootDioProvider, '/collector-applications/me'),
        if (_options == null) getRaw(ref, rootDioProvider, '/collector-applications/options'),
      ]);
      if (!mounted) return;
      setState(() {
        _mine = asJson(results[0]);
        if (results.length > 1) _options = asJson(results[1]);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = failureMessage(e);
        _loading = false;
      });
    }
  }

  /// Puts a fresh application answer into the page without another round trip.
  void _adopt(Json application) {
    if (application.isEmpty) return;
    setState(() {
      _mine = {
        ...?_mine,
        'hasApplication': true,
        'application': application,
      };
    });
  }

  Future<void> _openWizard() async {
    final options = _options;
    if (options == null) return;
    final result = await Navigator.of(context).push<Json>(
      MaterialPageRoute<Json>(
        fullscreenDialog: true,
        builder: (_) => ApplicationWizardPage(options: options, initial: _mine?['hasApplication'] == true ? _application : null),
      ),
    );
    if (!mounted) return;
    if (result != null) _adopt(result);
    _load();
  }

  Future<void> _post(String path, {Map<String, dynamic>? body, String? done, bool openAfter = false}) async {
    setState(() => _busy = true);
    try {
      final reply = await sendRequest(ref.read(rootDioProvider), 'POST', path, body: body ?? <String, dynamic>{});
      if (!mounted) return;
      _adopt(asJson(reply));
      if (done != null) Helpers.showToast(done);
      if (openAfter) {
        setState(() => _busy = false);
        await _openWizard();
      }
    } catch (e) {
      if (mounted) Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final ok = await _confirm(
      'Send your application?',
      'A team member will review it. You can still follow every step here, and we will email you at each change.',
      'Send application',
    );
    if (ok == true) await _post('/collector-applications/me/submit', done: 'Application sent.');
  }

  Future<void> _withdraw() async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Withdraw your application?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('You can start a new one whenever you like.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Why? (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep it')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Withdraw')),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (ok == true) {
      await _post('/collector-applications/me/withdraw', body: {if (reason.isNotEmpty) 'reason': reason}, done: 'Application withdrawn.');
    }
  }

  Future<bool?> _confirm(String title, String message, String action) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Not yet')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(action)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) return const LoadingPane();
    if (_error != null && _mine == null) return ErrorPane(message: _error!, onRetry: _load);
    final mine = _mine ?? <String, dynamic>{};
    final has = mine['hasApplication'] == true;
    return RefreshIndicator(
      color: p.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
        children: has ? _hub(context, mine) : _intro(context, mine),
      ),
    );
  }

  List<Widget> _intro(BuildContext context, Json mine) {
    final p = context.palette;
    final canApply = mine['canApply'] == true;
    final checklist = objs(mine['checklist']);
    return [
      const CollectorHero(),
      const SizedBox(height: 18),
      const PanelTitle(
        title: 'Become a Garbigo collector',
        subtitle: 'Work with the people in your area who need their waste collected. Apply here in a few guided steps.',
      ),
      const SizedBox(height: 16),
      if (!canApply)
        InfoBanner(
          message: text(mine['message']).isEmpty ? 'You cannot apply with this account.' : text(mine['message']),
          icon: Icons.info_outline,
          tone: p.warning,
        )
      else ...[
        AdaptiveGrid(
          minTileWidth: 230,
          children: [
            _step(context, Icons.edit_note, '1. Tell us about you', 'Your details, where you work and when you are free.'),
            _step(context, Icons.folder_open_outlined, '2. Add your documents', 'Pictures or PDFs. Your ID is checked on the spot.'),
            _step(context, Icons.verified_user_outlined, '3. We review', 'A team member checks everything and tells you the result.'),
            _step(context, Icons.local_shipping_outlined, '4. Start collecting', 'Your account becomes a collector account.'),
          ],
        ),
        if (checklist.isNotEmpty) ...[
          const SizedBox(height: 18),
          const BlockTitle('What to have ready', icon: Icons.checklist),
          const SizedBox(height: 8),
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (final r in checklist)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(r['required'] == true ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18, color: p.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(text(r['label']), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5)),
                              Text(text(r['description']), style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35)),
                            ],
                          ),
                        ),
                        if (r['required'] != true) Text('optional', style: TextStyle(color: p.textMuted, fontSize: 11.5)),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'More documents may be needed for your vehicle and services. We tell you as you go.',
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _options == null ? null : _openWizard,
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Start my application'),
          ),
        ),
      ],
    ];
  }

  Widget _step(BuildContext context, IconData icon, String title, String body) {
    final p = context.palette;
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: p.primary, size: 26),
          const SizedBox(height: 10),
          Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 14.5)),
          const SizedBox(height: 4),
          Text(body, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
        ],
      ),
    );
  }

  List<Widget> _hub(BuildContext context, Json mine) {
    final p = context.palette;
    final app = _application;
    final status = obj(app['status']);
    final code = text(status['code']);
    final tone = applicationTone(context, code);
    final progress = obj(app['progress']);
    final corrections = (app['corrections'] is List) ? (app['corrections'] as List).map(text).toList() : <String>[];
    final steps = (app['nextSteps'] is List) ? (app['nextSteps'] as List).map(text).toList() : <String>[];
    final docs = objs(app['documents']);
    final timeline = objs(app['timeline']);
    final editable = app['editable'] == true;
    final note = text(app['lastNoteFromTeam']);
    final sections = objs(progress['sections']);
    return [
      Panel(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              text(status['label']),
                              style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 22, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Pill(text(app['referenceNumber']), color: tone),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(text(status['message']), style: TextStyle(color: p.textMuted, height: 1.4)),
                      if (asInt(app['attemptNumber']) > 1)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('Attempt ${asInt(app['attemptNumber'])}', style: TextStyle(color: p.textMuted, fontSize: 12)),
                        ),
                    ],
                  ),
                ),
                if (code == 'DRAFT' || code == 'MORE_INFO_NEEDED') ...[
                  const SizedBox(width: 12),
                  ProgressRing(percent: asInt(progress['percent']), label: 'complete'),
                ],
              ],
            ),
            const SizedBox(height: 14),
            ApplicationJourney(status: code),
          ],
        ),
      ),
      if (note.isNotEmpty || corrections.isNotEmpty) ...[
        const SizedBox(height: 12),
        Panel(
          borderColor: tone,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BlockTitle('A note from our team', icon: Icons.mark_email_unread_outlined),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(note, style: TextStyle(color: p.textStrong, height: 1.45)),
              ],
              if (corrections.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('To fix', style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 4),
                for (final c in corrections)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.edit_outlined, size: 15, color: tone),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c, style: TextStyle(color: p.textStrong, fontSize: 13, height: 1.35))),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (editable)
            FilledButton.icon(
              onPressed: _busy ? null : _openWizard,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(code == 'DRAFT' ? 'Continue my application' : 'Make the changes'),
            ),
          if (app['canSubmit'] == true)
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: const Icon(Icons.send_outlined, size: 18),
              label: Text(code == 'MORE_INFO_NEEDED' ? 'Send again' : 'Send application'),
            ),
          if (app['canReapply'] == true)
            FilledButton.icon(
              onPressed: _busy ? null : () => _post('/collector-applications/me/reapply', openAfter: true),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Start a new application'),
            ),
          if (app['canWithdraw'] == true)
            OutlinedButton(onPressed: _busy ? null : _withdraw, child: const Text('Withdraw')),
        ],
      ),
      if (text(app['reapplyMessage']).isNotEmpty && app['canReapply'] != true)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: InfoBanner(message: text(app['reapplyMessage']), icon: Icons.schedule, tone: p.warning),
        ),
      if (steps.isNotEmpty) ...[
        const SizedBox(height: 16),
        const BlockTitle('What happens next', icon: Icons.flag_outlined),
        const SizedBox(height: 8),
        for (final s in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.chevron_right, size: 18, color: p.primary),
                const SizedBox(width: 6),
                Expanded(child: Text(s, style: TextStyle(color: p.textStrong, height: 1.4))),
              ],
            ),
          ),
      ],
      if (code == 'DRAFT' || code == 'MORE_INFO_NEEDED') ...[
        const SizedBox(height: 16),
        const BlockTitle('Your progress', icon: Icons.donut_large_outlined),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in sections)
              Pill(text(s['name']), color: s['done'] == true ? p.success : p.warning),
          ],
        ),
      ],
      const SizedBox(height: 16),
      IdentityCheckCard(app: app, editable: editable, onChanged: _adopt),
      const SizedBox(height: 16),
      const BlockTitle('Your documents', icon: Icons.folder_open_outlined),
      const SizedBox(height: 8),
      if (docs.isEmpty)
        Text('Nothing uploaded yet.', style: TextStyle(color: p.textMuted))
      else
        for (final d in docs) _docRow(context, d),
      const SizedBox(height: 16),
      const BlockTitle('History', icon: Icons.history),
      const SizedBox(height: 8),
      Panel(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            for (var i = 0; i < timeline.length; i++) _timelineRow(context, timeline[i], last: i == timeline.length - 1),
          ],
        ),
      ),
    ];
  }

  Widget _docRow(BuildContext context, Json d) {
    final p = context.palette;
    final review = text(d['reviewStatus']);
    final tone = review == 'VERIFIED' ? p.success : (review == 'REJECTED' ? p.danger : p.warning);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(text(d['typeLabel']), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700))),
                Pill(text(d['reviewStatusLabel']), color: tone),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              [text(d['fileName']), text(d['sizeLabel'])].where((s) => s.isNotEmpty).join(', '),
              style: TextStyle(color: p.textMuted, fontSize: 12),
            ),
            if (text(d['reviewNote']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(text(d['reviewNote']), style: TextStyle(color: p.danger, fontSize: 12.5)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _timelineRow(BuildContext context, Json t, {required bool last}) {
    final p = context.palette;
    final items = (t['items'] is List) ? (t['items'] as List).map(text).toList() : <String>[];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 5),
                Container(width: 10, height: 10, decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle)),
                if (!last) Expanded(child: Container(width: 2, color: p.outline)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text(t['title']), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5)),
                  if (text(t['note']).isNotEmpty) Text(text(t['note']), style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35)),
                  for (final i in items) Text('- $i', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                  Text(
                    '${text(t['actorName'])}, ${displayValue(t['at'])}',
                    style: TextStyle(color: p.textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
