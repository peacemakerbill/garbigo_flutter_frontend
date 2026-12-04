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

/// Ready-made reasons for sending an application back or closing it. Picking one adds its sentence to the note the
/// applicant will read and its line to the list of corrections, and the reviewer can edit both.
class DecisionTemplate {
  const DecisionTemplate(this.title, this.note, this.correction);

  final String title;
  final String note;
  final String correction;
}

const List<DecisionTemplate> returnTemplates = [
  DecisionTemplate(
    'Blurry or unreadable picture',
    'One of your pictures is too blurry to read. Please take it again in good light and hold the phone steady.',
    'Retake the blurry picture',
  ),
  DecisionTemplate(
    'Name does not match',
    'The name on your document does not match the name on your Garbigo profile. Please correct your profile name or upload the right document.',
    'Make your profile name match your document',
  ),
  DecisionTemplate(
    'Expired document',
    'A document you uploaded has expired. Please upload a valid one.',
    'Upload a valid document that has not expired',
  ),
  DecisionTemplate(
    'Missing page or side',
    'A page or side of a document is missing. Please upload the complete document.',
    'Upload the missing page or side',
  ),
  DecisionTemplate(
    'Photo does not match',
    'We could not match the photo on your ID with you. Please add a clear, recent photo of your face and a sharp picture of the ID.',
    'Add a clear recent photo of your face',
  ),
  DecisionTemplate(
    'Number not readable',
    'We could not read the number on your document. Please upload a closer, sharper picture of it.',
    'Upload a sharper picture that shows the number',
  ),
  DecisionTemplate(
    'Details incomplete',
    'Some of your details are incomplete or unclear. Please review each step and fill in what is missing.',
    'Complete the missing details',
  ),
];

const List<DecisionTemplate> rejectTemplates = [
  DecisionTemplate(
    'Identity not verified',
    'We could not verify your identity with the documents provided.',
    'Provide documents that clearly show your identity',
  ),
  DecisionTemplate(
    'Documents not valid',
    'One or more documents could not be accepted as valid.',
    'Provide valid, current documents',
  ),
  DecisionTemplate(
    'Identity already in use',
    'The identity on this application is already used by another application.',
    'Contact support if you believe this is a mistake',
  ),
  DecisionTemplate(
    'Requirements not met',
    'The application does not meet the requirements for collectors at this time.',
    'Review the requirements before applying again',
  ),
];

/// Asks for the note, the corrections and the internal note behind a decision. Returns the request body for the status
/// call, or null when the reviewer backs out.
Future<Map<String, dynamic>?> askDecision(BuildContext context, {required String code, required String label}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _DecisionDialog(code: code, label: label),
  );
}

class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({required this.code, required this.label});

  final String code;
  final String label;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final TextEditingController _note = TextEditingController();
  final TextEditingController _internal = TextEditingController();
  final TextEditingController _correction = TextEditingController();
  final List<String> _corrections = [];
  final Set<String> _picked = {};
  bool _again = true;

  bool get _returning => widget.code == 'MORE_INFO_NEEDED';
  bool get _rejecting => widget.code == 'REJECTED';
  bool get _needsNote => _returning || _rejecting;

  @override
  void dispose() {
    _note.dispose();
    _internal.dispose();
    _correction.dispose();
    super.dispose();
  }

  void _toggle(DecisionTemplate t) {
    setState(() {
      if (_picked.remove(t.title)) {
        _corrections.remove(t.correction);
        _note.text = _note.text.replaceAll(t.note, '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
      } else {
        _picked.add(t.title);
        if (!_corrections.contains(t.correction) && _corrections.length < 10) _corrections.add(t.correction);
        final current = _note.text.trim();
        _note.text = current.isEmpty ? t.note : '$current ${t.note}';
      }
    });
  }

  void _addCorrection() {
    final v = _correction.text.trim();
    if (v.isEmpty || _corrections.length >= 10) return;
    setState(() => _corrections.add(v));
    _correction.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final templates = _returning ? returnTemplates : (_rejecting ? rejectTemplates : const <DecisionTemplate>[]);
    return AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      title: Text(widget.label),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (templates.isNotEmpty) ...[
                Text('Quick reasons', style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in templates)
                      FilterChip(
                        label: Text(t.title),
                        selected: _picked.contains(t.title),
                        onSelected: (_) => _toggle(t),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _note,
                maxLines: 4,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: _needsNote ? 'Message to the applicant (required)' : 'Message to the applicant (optional)',
                  helperText: 'They will read this.',
                ),
              ),
              if (_needsNote) ...[
                const SizedBox(height: 8),
                Text('What they should fix', style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 6),
                if (_corrections.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in _corrections) InputChip(label: Text(c), onDeleted: () => setState(() => _corrections.remove(c))),
                    ],
                  ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _correction,
                        maxLength: 200,
                        onSubmitted: (_) => _addCorrection(),
                        decoration: const InputDecoration(hintText: 'Add a point', counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(onPressed: _addCorrection, child: const Text('Add')),
                  ],
                ),
              ],
              if (_rejecting)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _again,
                  onChanged: (v) => setState(() => _again = v),
                  title: const Text('They may apply again'),
                  subtitle: const Text('Turn off to make this decision final.'),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _internal,
                maxLines: 2,
                maxLength: 1000,
                decoration: const InputDecoration(labelText: 'Internal note (optional)', helperText: 'Only staff can read this.'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final note = _note.text.trim();
            if (_needsNote && note.length < 10) {
              Helpers.showToast('Write at least a short sentence for the applicant.', isError: true);
              return;
            }
            Navigator.of(context).pop(<String, dynamic>{
              'status': widget.code,
              if (note.isNotEmpty) 'note': note,
              if (_internal.text.trim().isNotEmpty) 'internalNote': _internal.text.trim(),
              if (_needsNote && _corrections.isNotEmpty) 'corrections': _corrections,
              if (_rejecting) 'allowReapply': _again,
            });
          },
          child: Text(widget.label),
        ),
      ],
    );
  }
}

/// Lets an administrator or operations lead hand an application to a colleague. Returns the chosen id, an empty string
/// to take it off its reviewer, or null when cancelled.
Future<String?> askReviewer(BuildContext context, WidgetRef ref, {String? current}) async {
  List<Json> people;
  try {
    people = objs(await getRaw(ref, rootDioProvider, '/collector-applications/reviewers'));
  } catch (e) {
    Helpers.showToast(failureMessage(e), isError: true);
    return null;
  }
  if (!context.mounted) return null;
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      return SimpleDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Assign to'),
        children: [
          for (final person in people)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(text(person['id'])),
              child: Row(
                children: [
                  Icon(text(person['id']) == current ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18, color: p.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(text(person['name']), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
                  ),
                  Text(
                    '${prettyEnum(text(person['role']))}, ${asInt(person['openApplications'])} open',
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          if (current != null && current.isNotEmpty)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(''),
              child: Text('Take it off its reviewer', style: TextStyle(color: p.danger)),
            ),
        ],
      );
    },
  );
}

/// Opens a document in a large view. Pictures zoom, PDFs and other files offer a download.
Future<void> viewDocument(BuildContext context, WidgetRef ref, Json doc) {
  final path = text(doc['fileUrl']);
  final name = text(doc['fileName']).isEmpty ? 'document' : text(doc['fileName']);
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      return Dialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        text(doc['typeLabel']).isEmpty ? name : text(doc['typeLabel']),
                        style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                    IconButton(tooltip: 'Close', onPressed: () => Navigator.of(ctx).pop(), icon: const Icon(Icons.close)),
                  ],
                ),
                const SizedBox(height: 8),
                if (isImageDoc(doc))
                  AuthImage(path: path, height: 460, title: text(doc['typeLabel']))
                else
                  const InfoBanner(message: 'This file cannot be previewed here. Download it to open it.', icon: Icons.picture_as_pdf_outlined),
                const SizedBox(height: 10),
                Text(
                  [name, text(doc['sizeLabel']), if (text(doc['documentNumber']).isNotEmpty) 'No. ${text(doc['documentNumber'])}']
                      .where((s) => s.isNotEmpty)
                      .join(', '),
                  style: TextStyle(color: p.textMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await downloadTo(ref, path, name);
                      } catch (e) {
                        Helpers.showToast(failureMessage(e), isError: true);
                      }
                    },
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Download'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// The reviewer's side of the identity check: the ID pictures, what the automatic check found, and the five points the
/// reviewer confirms by looking. Confirming marks the ID documents verified. Rejecting needs a note the applicant sees.
class IdentityReviewPanel extends ConsumerStatefulWidget {
  const IdentityReviewPanel({super.key, required this.detail, required this.base, required this.canDecide, required this.onChanged});

  final Json detail;
  final String base;
  final bool canDecide;
  final ValueChanged<Json> onChanged;

  @override
  ConsumerState<IdentityReviewPanel> createState() => _IdentityReviewPanelState();
}

class _IdentityReviewPanelState extends ConsumerState<IdentityReviewPanel> {
  final TextEditingController _note = TextEditingController();
  bool _photo = false;
  bool _name = false;
  bool _number = false;
  bool _expiry = false;
  bool _genuine = false;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _allTicked => _photo && _name && _number && _expiry && _genuine;

  Future<void> _send(String status) async {
    if (status == 'REJECTED' && _note.text.trim().length < 10) {
      Helpers.showToast('Tell the applicant what is wrong with the document, in at least a short sentence.', isError: true);
      return;
    }
    if (status == 'CONFIRMED' && !_allTicked) {
      Helpers.showToast('Tick every point you checked first.', isError: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final reply = await sendRequest(ref.read(rootDioProvider), 'PUT', '${widget.base}/identity-review', body: {
        'status': status,
        'photoMatches': _photo,
        'nameMatches': _name,
        'numberMatches': _number,
        'notExpired': _expiry,
        'looksGenuine': _genuine,
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      if (!mounted) return;
      widget.onChanged(asJson(reply));
      Helpers.showToast(status == 'CONFIRMED' ? 'Identity confirmed.' : 'The applicant was asked for a new document.');
    } catch (e) {
      if (mounted) Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final identity = obj(widget.detail['identity']);
    final state = text(identity['state']).isEmpty ? 'NOT_CHECKED' : text(identity['state']);
    final tone = identityTone(context, state);
    final docs = objs(widget.detail['documents']);
    final front = docs.where((d) => text(d['type']) == 'ID_FRONT').toList();
    final back = docs.where((d) => text(d['type']) == 'ID_BACK').toList();
    final checks = objs(identity['checks']);
    final decided = text(identity['reviewStatus']).isNotEmpty;
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BlockTitle(
            'Identity check',
            icon: Icons.badge_outlined,
            trailing: Pill(text(identity['stateLabel']).isEmpty ? identityShortLabel(state) : text(identity['stateLabel']), color: tone),
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (text(identity['idTypeLabel']).isNotEmpty) text(identity['idTypeLabel']),
              if (text(identity['maskedNumber']).isNotEmpty) text(identity['maskedNumber']),
              if (identity['expiresAt'] != null) 'expires ${text(identity['expiresAt'])}',
            ].join(', '),
            style: TextStyle(color: p.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (front.isEmpty)
            const InfoBanner(message: 'The applicant has not uploaded the front of their ID yet.', icon: Icons.hourglass_empty)
          else
            LayoutBuilder(
              builder: (context, box) {
                final pair = box.maxWidth >= 520 && back.isNotEmpty;
                final frontView = _idPicture(context, 'Front', front.first);
                final backView = back.isEmpty ? null : _idPicture(context, 'Back', back.first);
                if (!pair) {
                  return Column(children: [frontView, if (backView != null) ...[const SizedBox(height: 10), backView]]);
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Expanded(child: frontView), const SizedBox(width: 12), Expanded(child: backView!)],
                );
              },
            ),
          if (checks.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Automatic check', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in checks) Pill(text(c['title']), color: c['passed'] == true ? p.success : p.danger),
              ],
            ),
            for (final c in checks.where((c) => c['passed'] != true && text(c['detail']).isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('${text(c['title'])}: ${text(c['detail'])}', style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35)),
              ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                state == 'NOT_CHECKED' ? 'No automatic check result. Check the document by eye.' : '',
                style: TextStyle(color: p.textMuted, fontSize: 12.5),
              ),
            ),
          if (decided) ...[
            const SizedBox(height: 12),
            InfoBanner(
              message: text(identity['reviewStatus']) == 'CONFIRMED'
                  ? 'Confirmed by ${text(identity['reviewedBy'])}, ${displayValue(identity['reviewedAt'])}.'
                  : 'Rejected by ${text(identity['reviewedBy'])}, ${displayValue(identity['reviewedAt'])}. ${text(identity['reviewNote'])}',
              icon: text(identity['reviewStatus']) == 'CONFIRMED' ? Icons.verified_outlined : Icons.report_gmailerrorred_outlined,
              tone: text(identity['reviewStatus']) == 'CONFIRMED' ? p.success : p.danger,
            ),
          ],
          if (widget.canDecide && front.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Your check', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5)),
            _tick('The photo on the document matches the applicant', _photo, (v) => setState(() => _photo = v)),
            _tick('The name matches the account', _name, (v) => setState(() => _name = v)),
            _tick('The document number matches what they entered', _number, (v) => setState(() => _number = v)),
            _tick('The document has not expired', _expiry, (v) => setState(() => _expiry = v)),
            _tick('The document looks genuine and unaltered', _genuine, (v) => setState(() => _genuine = v)),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Note for the applicant (needed to reject)',
                helperText: 'If you reject, the applicant reads this.',
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _busy || !_allTicked ? null : () => _send('CONFIRMED'),
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: const Text('Confirm identity'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _send('REJECTED'),
                  icon: const Icon(Icons.report_gmailerrorred_outlined, size: 18),
                  label: const Text('Needs a new document'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _idPicture(BuildContext context, String side, Json doc) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(side, style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w700, fontSize: 12)),
        const SizedBox(height: 4),
        if (isImageDoc(doc))
          AuthImage(path: text(doc['fileUrl']), height: 190, title: 'ID $side')
        else
          OutlinedButton.icon(
            onPressed: () => viewDocument(context, ref, doc),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: Text(text(doc['fileName'])),
          ),
      ],
    );
  }

  Widget _tick(String label, bool value, ValueChanged<bool> onChanged) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      value: value,
      onChanged: (v) => onChanged(v ?? false),
      title: Text(label, style: const TextStyle(fontSize: 13.5)),
    );
  }
}
