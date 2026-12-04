import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/applications/application_kit.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The applicant's side of the identity check: run the automatic check on the ID pictures, see what passed and what to
/// fix, type the number when it cannot be read, or ask a team member to look by hand. [app] is the whole application
/// answer and [onChanged] receives the new one after every call.
class IdentityCheckCard extends ConsumerStatefulWidget {
  const IdentityCheckCard({super.key, required this.app, required this.editable, required this.onChanged});

  final Json app;
  final bool editable;
  final ValueChanged<Json> onChanged;

  @override
  ConsumerState<IdentityCheckCard> createState() => _IdentityCheckCardState();
}

class _IdentityCheckCardState extends ConsumerState<IdentityCheckCard> {
  final TextEditingController _number = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _call(String path, {Map<String, dynamic>? body}) async {
    setState(() => _busy = true);
    try {
      final reply = await sendRequest(ref.read(rootDioProvider), 'POST', path, body: body ?? <String, dynamic>{});
      if (!mounted) return;
      widget.onChanged(asJson(reply));
    } catch (e) {
      if (mounted) Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run() {
    final typed = _number.text.trim();
    return _call('/collector-applications/me/identity-check', body: {if (typed.isNotEmpty) 'idNumber': typed});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final identity = obj(widget.app['identity']);
    final state = text(identity['state']).isEmpty ? 'NOT_CHECKED' : text(identity['state']);
    final tone = identityTone(context, state);
    final available = identity['autoCheckAvailable'] == true;
    final checks = objs(identity['checks']);
    final docs = objs(widget.app['documents']);
    final hasFront = docs.any((d) => text(d['type']) == 'ID_FRONT');
    final failed = checks.where((c) => c['passed'] != true).toList();
    final needsNumber = state == 'NEEDS_NUMBER' || failed.any((c) => text(c['code']) == 'NUMBER_NOT_ON_DOCUMENT');
    final canAsk = state == 'CHECK_FAILED' || state == 'NEEDS_NUMBER';
    final locked = state == 'CONFIRMED';
    final canRun = widget.editable && available && !locked && state != 'MANUAL';

    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BlockTitle(
            'Identity document check',
            icon: Icons.badge_outlined,
            trailing: Pill(text(identity['stateLabel']).isEmpty ? identityShortLabel(state) : text(identity['stateLabel']), color: tone),
          ),
          const SizedBox(height: 8),
          Text(text(identity['message']), style: TextStyle(color: p.textMuted, height: 1.4)),
          if (text(identity['maskedNumber']).isNotEmpty || text(identity['idTypeLabel']).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (text(identity['idTypeLabel']).isNotEmpty) text(identity['idTypeLabel']),
                if (text(identity['maskedNumber']).isNotEmpty) text(identity['maskedNumber']),
                if (identity['expiresAt'] != null) 'expires ${text(identity['expiresAt'])}',
              ].join(', '),
              style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
          if (checks.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final c in checks) _checkRow(context, c),
          ],
          if (!available && !locked) ...[
            const SizedBox(height: 12),
            const InfoBanner(
              message: 'Documents are checked by a team member after you submit. Make sure the pictures are sharp and show all four corners.',
              icon: Icons.person_search_outlined,
            ),
          ],
          if (canRun) ...[
            const SizedBox(height: 14),
            _tips(context),
            if (needsNumber) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _number,
                textCapitalization: TextCapitalization.characters,
                maxLength: 40,
                decoration: const InputDecoration(
                  labelText: 'Document number',
                  helperText: 'Type it exactly as printed on the document, then check again.',
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _busy || !hasFront ? null : _run,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.fact_check_outlined, size: 18),
                  label: Text(state == 'NOT_CHECKED' ? 'Check my document' : 'Check again'),
                ),
                if (canAsk)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _call('/collector-applications/me/identity-check/manual'),
                    icon: const Icon(Icons.support_agent_outlined, size: 18),
                    label: const Text('Ask a team member to check'),
                  ),
              ],
            ),
            if (!hasFront)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Upload the front of your ID document first.', style: TextStyle(color: p.warning, fontSize: 12.5)),
              ),
          ],
        ],
      ),
    );
  }

  Widget _checkRow(BuildContext context, Json c) {
    final p = context.palette;
    final passed = c['passed'] == true;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(passed ? Icons.check_circle : Icons.cancel, size: 18, color: passed ? p.success : p.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text(c['title']), style: TextStyle(color: p.textStrong, fontSize: 13.5, fontWeight: FontWeight.w600)),
                if (!passed && text(c['detail']).isNotEmpty)
                  Text(text(c['detail']), style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tips(BuildContext context) {
    final p = context.palette;
    const tips = [
      'Lay the document flat on a plain, dark surface.',
      'Fill the frame and keep all four corners in view.',
      'Use daylight. Avoid glare, shadows and your fingers.',
      'Take the front and the back as separate pictures.',
      'Use a fresh photo from your camera, not an edited or screenshot copy.',
    ];
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 4),
        title: Text('How to take a picture that passes', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5)),
        leading: Icon(Icons.lightbulb_outline, color: p.tertiary, size: 20),
        children: [
          for (final tip in tips)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check, size: 15, color: p.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tip, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
