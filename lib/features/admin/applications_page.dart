import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/export/export_dialog.dart';
import 'package:garbigo_frontend/core/export/export_models.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/applications/application_kit.dart';
import 'package:garbigo_frontend/features/applications/staff_review_widgets.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

const List<String> _waitingStatuses = ['SUBMITTED', 'PROCESSING', 'MORE_INFO_NEEDED', 'VERIFIED'];

/// The queue of people who want to become collectors: pick one up, check the documents, ask for changes or approve.
class ApplicationsPage extends ConsumerStatefulWidget {
  const ApplicationsPage({super.key});

  @override
  ConsumerState<ApplicationsPage> createState() => _ApplicationsPageState();
}

class _ApplicationsPageState extends ConsumerState<ApplicationsPage> {
  static const int _pageSize = 20;

  final TextEditingController _search = TextEditingController();
  Timer? _searchTimer;
  final List<Json> _rows = [];
  Json? _stats;
  String? _status;
  String _scope = 'all';
  String? _error;
  bool _loading = true;
  bool _more = false;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _rows.clear();
      _page = 0;
    });
    final stats = await getJson(ref, rootDioProvider, '/collector-applications/stats');
    if (!mounted) return;
    _stats = stats;
    await _loadPage();
  }

  Future<void> _loadPage() async {
    try {
      final body = await getRaw(ref, rootDioProvider, '/collector-applications', query: {..._filters(), 'page': _page, 'size': _pageSize, 'sortBy': 'submittedAt', 'direction': 'desc'});
      if (!mounted) return;
      final rows = extractItems(body);
      setState(() {
        _rows.addAll(rows);
        _more = hasMorePages(body, _page, _pageSize, rows.length);
        _page += 1;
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

  Map<String, dynamic> _filters() => {
        'status': _status == null ? _waitingStatuses : [_status!],
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
        if (_scope == 'mine') 'assignedTo': 'me',
        if (_scope == 'free') 'unassigned': true,
      };

  ExportTable _exportTable() {
    return exportTableFromMaps(
      title: 'Collector applications',
      subtitle: _search.text.trim().isEmpty ? 'Newest first' : 'Search: ${_search.text.trim()}',
      fileStem: 'collector-applications',
      rows: _rows,
      fields: [
        ExportField('Applicant', (r) => text(r['applicantName'])),
        ExportField('Reference', (r) => text(r['referenceNumber'])),
        ExportField('Status', (r) => text(obj(r['status'])['code'])),
        ExportField('City', (r) => text(r['city'])),
        ExportField('Country', (r) => text(r['country'])),
        ExportField('Vehicle', (r) => prettyEnum(text(r['vehicleType']))),
        ExportField('Documents verified', (r) => asInt(r['documentsVerified']), numeric: true),
        ExportField('Documents required', (r) => asInt(r['documentsRequired']), numeric: true),
        ExportField('Complete percent', (r) => asInt(r['completionPercent']), numeric: true),
        ExportField('With', (r) => text(r['assignedToName'])),
        ExportField('Days waiting', (r) => r['daysWaiting'] is num ? asInt(r['daysWaiting']) : null, numeric: true),
        ExportField('Submitted', (r) => text(r['submittedAt'])),
      ],
    );
  }

  Future<void> _open(Json row) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
          child: ApplicationDetailView(id: text(row['id'])),
        ),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final stats = _stats;
    final byStatus = numMap(stats?['byStatus']);
    return RefreshIndicator(
      color: p.primary,
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          Row(
            children: [
              const Expanded(
                child: PanelTitle(
                  title: 'Collector applications',
                  subtitle: 'Newest first. Search by name, email, reference or place.',
                ),
              ),
              ExportButton(compact: true, label: 'Export applications', tableBuilder: _exportTable),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loading ? null : _reload,
                icon: Icon(Icons.refresh, color: p.textStrong),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (stats != null)
            AdaptiveGrid(
              minTileWidth: 210,
              children: [
                KpiCard(label: 'Waiting for review', value: '${asInt(stats['awaitingReview'])}', icon: Icons.hourglass_top, tone: p.warning),
                KpiCard(label: 'Not picked up', value: '${asInt(stats['unassigned'])}', icon: Icons.person_search_outlined, tone: p.danger),
                KpiCard(label: 'Sent, 7 days', value: '${asInt(stats['submittedLast7Days'])}', icon: Icons.outbox_outlined),
                KpiCard(
                  label: 'Oldest waiting',
                  value: stats['oldestWaitingDays'] == null ? 'None' : '${asInt(stats['oldestWaitingDays'])} days',
                  icon: Icons.schedule,
                  tone: p.tertiary,
                ),
              ],
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _reload(),
                  onChanged: (_) {
                    _searchTimer?.cancel();
                    _searchTimer = Timer(const Duration(milliseconds: 400), () {
                      if (mounted) _reload();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search by name, email, reference or place',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              _reload();
                            },
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in const [('all', 'Everyone'), ('mine', 'Mine'), ('free', 'Not picked up')])
                _chip(context, s.$2, _scope == s.$1, () {
                  _scope = s.$1;
                  _reload();
                }),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(context, 'In the queue', _status == null, () {
                _status = null;
                _reload();
              }),
              for (final s in const ['SUBMITTED', 'PROCESSING', 'MORE_INFO_NEEDED', 'VERIFIED', 'ACCEPTED', 'REJECTED'])
                _chip(
                  context,
                  '${prettyEnum(s)}${byStatus.containsKey(s) ? ' ${byStatus[s]!.toStringAsFixed(0)}' : ''}',
                  _status == s,
                  () {
                    _status = s;
                    _reload();
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading && _rows.isEmpty)
            const LoadingPane()
          else if (_error != null && _rows.isEmpty)
            ErrorPane(message: _error!, onRetry: _reload)
          else if (_rows.isEmpty)
            const EmptyPane(
              title: 'No applications here',
              message: 'Nothing matches this filter.',
              icon: Icons.assignment_ind_outlined,
            )
          else ...[
            for (final row in _rows) _row(context, row),
            if (_more)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(
                  child: OutlinedButton(onPressed: _loadPage, child: const Text('Show more')),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, bool selected, VoidCallback onTap) {
    final p = context.palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: p.primarySoft,
      backgroundColor: p.surface,
      side: BorderSide(color: selected ? p.primary : p.outline),
      labelStyle: TextStyle(
        color: selected ? p.primary : p.textMuted,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }

  Widget _row(BuildContext context, Json row) {
    final p = context.palette;
    final status = obj(row['status']);
    final code = text(status['code']);
    final tone = applicationTone(context, code);
    final waiting = row['daysWaiting'];
    final place = [text(row['city']), text(row['country'])].where((s) => s.isNotEmpty).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        onTap: () => _open(row),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          text(row['applicantName']).isEmpty ? 'Unnamed applicant' : text(row['applicantName']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Pill(text(status['label']).isEmpty ? prettyEnum(code) : text(status['label']), color: tone),
                      if (text(row['identityState']).isNotEmpty && text(row['identityState']) != 'NOT_CHECKED') ...[
                        const SizedBox(width: 6),
                        Pill(identityShortLabel(text(row['identityState'])), color: identityTone(context, text(row['identityState']))),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      text(row['referenceNumber']),
                      if (place.isNotEmpty) place,
                      if (text(row['vehicleType']).isNotEmpty) prettyEnum(text(row['vehicleType'])),
                    ].join(', '),
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Documents ${asInt(row['documentsVerified'])} of ${asInt(row['documentsRequired'])} verified, '
                    '${asInt(row['completionPercent'])}% complete, '
                    '${text(row['assignedToName']).isEmpty ? 'not picked up' : 'with ${text(row['assignedToName'])}'}',
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (waiting != null)
                  Text(
                    '${asInt(waiting)} d',
                    style: TextStyle(
                      color: asInt(waiting) >= 3 ? p.danger : p.textStrong,
                      fontFamily: p.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                Text('waiting', style: TextStyle(color: p.textMuted, fontSize: 11)),
              ],
            ),
            Icon(Icons.chevron_right, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}

// the detail

/// One application: the person, their answers, the documents, the history and the actions staff can take.
class ApplicationDetailView extends ConsumerStatefulWidget {
  const ApplicationDetailView({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ApplicationDetailView> createState() => _ApplicationDetailViewState();
}

class _ApplicationDetailViewState extends ConsumerState<ApplicationDetailView> {
  Json? _d;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String get _base => '/collector-applications/${widget.id}';

  Future<void> _load() async {
    try {
      final body = await getRaw(ref, rootDioProvider, _base);
      if (!mounted) return;
      setState(() {
        _d = asJson(body);
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = failureMessage(e));
    }
  }

  /// Sends a change, shows the new state and reports problems in a toast.
  Future<void> _act(String method, String path, {dynamic body, String? done}) async {
    setState(() => _busy = true);
    try {
      final reply = await sendRequest(ref.read(rootDioProvider), method, path, body: body);
      if (!mounted) return;
      setState(() {
        _d = asJson(reply);
        _busy = false;
      });
      if (done != null) Helpers.showToast(done);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  Future<String?> _askNote(String title, {String hint = 'Note', bool required = false}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (required && value.isEmpty) return;
              Navigator.of(ctx).pop(value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _changeStatus(String code, String label) async {
    final body = await askDecision(context, code: code, label: label);
    if (body == null) return;
    await _act('PATCH', '$_base/status', body: body, done: 'Status updated.');
  }

  Future<void> _assign() async {
    final current = text(_d?['assignedToId']);
    final chosen = await askReviewer(context, ref, current: current);
    if (chosen == null) return;
    await _act('PUT', '$_base/assign', body: {if (chosen.isNotEmpty) 'reviewerId': chosen}, done: chosen.isEmpty ? 'Taken off its reviewer.' : 'Assigned.');
  }

  Future<void> _reviewDocument(Json doc, String status) async {
    String? note;
    if (status == 'REJECTED') {
      note = await _askNote('Why does this document need replacing?', hint: 'The applicant will see this.', required: true);
      if (note == null) return;
    }
    await _act('PATCH', '$_base/documents/${doc['id']}/review',
        body: {'status': status, if (note != null) 'note': note}, done: 'Document marked.');
  }

  Future<void> _addNote() async {
    final note = await _askNote('Internal note', hint: 'Only staff can read this.', required: true);
    if (note == null || note.isEmpty) return;
    await _act('POST', '$_base/notes', body: {'note': note}, done: 'Note added.');
  }

  Future<void> _promote() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Approve this collector?'),
        content: const Text('Their account becomes a collector account and they can start taking jobs. This is recorded in the history.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Not yet')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Approve')),
        ],
      ),
    );
    if (ok != true) return;
    await _act('POST', '$_base/promote', body: <String, dynamic>{}, done: 'Collector approved.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = _d;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  d == null ? 'Application' : text(obj(d['account'])['fullName']).isEmpty ? 'Application' : text(obj(d['account'])['fullName']),
                  style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: p.textStrong),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.outline),
        Expanded(
          child: d == null
              ? (_error != null ? ErrorPane(message: _error!, onRetry: _load) : const LoadingPane())
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: _sections(context, d),
                ),
        ),
      ],
    );
  }

  List<Widget> _sections(BuildContext context, Json d) {
    final p = context.palette;
    final status = obj(d['status']);
    final code = text(status['code']);
    final account = obj(d['account']);
    final progress = obj(d['progress']);
    final allowed = objs(d['allowedNextStatuses']);
    final docs = objs(d['documents']);
    final blockers = (d['blockers'] is List) ? (d['blockers'] as List).map(text).toList() : <String>[];
    final timeline = objs(d['timeline']);
    final notes = objs(d['internalNotes']);
    final details = obj(d['details']);
    final assigned = text(d['assignedToName']);
    // A finished application is read only. Nothing can be picked up, reassigned, decided or noted on it any more.
    final closed = const {'ACCEPTED', 'REJECTED', 'WITHDRAWN'}.contains(code);
    final canDecide = d['canDecide'] == true && !closed;
    final flags = (d['flags'] is List) ? (d['flags'] as List).map(text).where((f) => f.isNotEmpty).toList() : <String>[];
    final corrections = (d['corrections'] is List) ? (d['corrections'] as List).map(text).toList() : <String>[];
    return [
      Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Pill(text(status['label']).isEmpty ? prettyEnum(code) : text(status['label']), color: applicationTone(context, code)),
          Text(text(d['referenceNumber']), style: TextStyle(color: p.textMuted)),
          Text(assigned.isEmpty ? 'Not picked up yet' : 'With $assigned', style: TextStyle(color: p.textMuted)),
        ],
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (assigned.isEmpty && canDecide)
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _act('POST', '$_base/claim', body: <String, dynamic>{}, done: 'You picked this up.'),
              icon: const Icon(Icons.assignment_ind_outlined, size: 18),
              label: const Text('Pick up'),
            ),
          if (d['canAssign'] == true && !closed)
            OutlinedButton.icon(
              onPressed: _busy ? null : _assign,
              icon: const Icon(Icons.switch_account_outlined, size: 18),
              label: Text(assigned.isEmpty ? 'Assign' : 'Reassign'),
            ),
          if (canDecide)
            for (final next in allowed)
              _decisionButton(context, text(next['code']), text(next['label']).isEmpty ? prettyEnum(text(next['code'])) : text(next['label'])),
          if (d['canPromote'] == true && canDecide)
            FilledButton.icon(
              onPressed: _busy ? null : _promote,
              icon: const Icon(Icons.verified_outlined, size: 18),
              label: const Text('Approve collector'),
            ),
          if (canDecide)
            OutlinedButton.icon(
              onPressed: _busy ? null : _addNote,
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Add note'),
            ),
        ],
      ),
      if (blockers.isNotEmpty) ...[
        const SizedBox(height: 12),
        InfoBanner(message: 'Before approval: ${blockers.join(' ')}', icon: Icons.info_outline, tone: p.warning),
      ],
      if (closed) ...[
        const SizedBox(height: 12),
        InfoBanner(
          message: switch (code) {
            'ACCEPTED' => 'Approved. ${text(account['fullName']).isEmpty ? 'The applicant' : text(account['fullName'])} is now a ${prettyEnum(text(account['role'])).toLowerCase()} and can use the collector tools. Nothing more to do here.',
            'REJECTED' => 'Rejected. The applicant was told. This application is closed.',
            _ => 'Withdrawn by the applicant. This application is closed.',
          },
          icon: code == 'ACCEPTED' ? Icons.check_circle_outline : Icons.lock_outline,
          tone: code == 'ACCEPTED' ? p.success : (code == 'REJECTED' ? p.danger : p.textMuted),
        ),
      ] else if (!canDecide) ...[
        const SizedBox(height: 12),
        const InfoBanner(message: 'You can read this application but not decide on it.', icon: Icons.visibility_outlined),
      ],
      if (flags.isNotEmpty) ...[
        const SizedBox(height: 12),
        _flagsPanel(context, flags),
      ],
      if (corrections.isNotEmpty) ...[
        const SizedBox(height: 12),
        InfoBanner(message: 'Asked of the applicant: ${corrections.join('; ')}.', icon: Icons.fact_check_outlined, tone: p.tertiary),
      ],
      const SizedBox(height: 16),
      IdentityReviewPanel(
        key: ValueKey('identity-${widget.id}-${text(obj(d['identity'])['reviewStatus'])}'),
        detail: d,
        base: _base,
        canDecide: canDecide,
        onChanged: (fresh) => setState(() => _d = fresh),
      ),
      const SizedBox(height: 16),
      if (text(account['userId']).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: UserChip(
              userId: text(account['userId']),
              name: text(account['fullName']).isEmpty ? null : text(account['fullName']),
              photo: text(account['profilePictureUrl']).isEmpty ? null : text(account['profilePictureUrl']),
              subtitle: 'Applicant, tap to see their profile',
              radius: 20,
            ),
          ),
        ),
      _group(context, 'Applicant', [
        FactRow(label: 'Email', value: text(account['email'])),
        FactRow(label: 'Phone', value: text(account['phoneNumber']).isEmpty ? 'Not given' : text(account['phoneNumber'])),
        FactRow(label: 'Account', value: account['accountActive'] == true ? 'Active' : 'Switched off'),
        FactRow(label: 'Role now', value: prettyEnum(text(account['role']))),
        FactRow(label: 'Attempt', value: '${asInt(d['attemptNumber'])}'),
        FactRow(label: 'Sent', value: displayValue(d['submittedAt'])),
      ]),
      _group(context, 'Their answers', [
        for (final e in details.entries)
          if (_showable(e.value)) FactRow(label: prettyKey(e.key), value: _flat(e.value)),
      ]),
      _group(context, 'Progress ${asInt(progress['percent'])}%', [
        for (final s in objs(progress['sections']))
          FactRow(
            label: text(s['name']),
            value: s['done'] == true ? 'Done' : 'Missing',
            tone: s['done'] == true ? p.success : p.warning,
          ),
      ]),
      const SizedBox(height: 4),
      Text('Documents', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (docs.isEmpty)
        Text('Nothing uploaded yet.', style: TextStyle(color: p.textMuted))
      else
        for (final doc in docs) _docCard(context, doc, canDecide: canDecide),
      const SizedBox(height: 14),
      Text('History', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      for (final t in timeline)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text(t['title']), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13)),
              if (text(t['note']).isNotEmpty) Text(text(t['note']), style: TextStyle(color: p.textMuted, fontSize: 12.5)),
              Text(
                '${text(t['actorName']).isEmpty ? 'System' : text(t['actorName'])}, ${displayValue(t['at'])}',
                style: TextStyle(color: p.textMuted, fontSize: 11.5),
              ),
            ],
          ),
        ),
      if (notes.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text('Internal notes', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text(n['note']), style: TextStyle(color: p.textStrong, fontSize: 13)),
                Text(
                  '${text(n['authorName'])}, ${displayValue(n['at'])}',
                  style: TextStyle(color: p.textMuted, fontSize: 11.5),
                ),
              ],
            ),
          ),
      ],
    ];
  }

  /// A status button. Sending back and rejecting are worded for what they do, and rejecting is drawn in the danger colour.
  Widget _decisionButton(BuildContext context, String code, String label) {
    final p = context.palette;
    final shown = switch (code) {
      'MORE_INFO_NEEDED' => 'Return for changes',
      'REJECTED' => 'Reject',
      'VERIFIED' => 'Verify and approve',
      _ => 'Move to $label',
    };
    final danger = code == 'REJECTED';
    return OutlinedButton(
      onPressed: _busy ? null : () => _changeStatus(code, shown),
      style: danger ? OutlinedButton.styleFrom(foregroundColor: p.danger, side: BorderSide(color: p.danger)) : null,
      child: Text(shown),
    );
  }

  Widget _flagsPanel(BuildContext context, List<String> flags) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.warning.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_outlined, size: 18, color: p.warning),
              const SizedBox(width: 8),
              Text('Look at these first', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 14)),
            ],
          ),
          const SizedBox(height: 6),
          for (final f in flags)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 8),
                    child: Container(width: 5, height: 5, decoration: BoxDecoration(color: p.warning, shape: BoxShape.circle)),
                  ),
                  Expanded(child: Text(f, style: TextStyle(color: p.textStrong, fontSize: 13, height: 1.35))),
                ],
              ),
            ),
        ],
      ),
    );
  }

  bool _showable(dynamic value) {
    if (value == null) return false;
    if (value is String) return value.trim().isNotEmpty;
    if (value is List) return value.isNotEmpty;
    if (value is Map) return value.values.any(_showable);
    return true;
  }

  String _flat(dynamic value) {
    if (value is bool) return value ? 'Yes' : 'No';
    if (value is List) return value.map(_flat).join(', ');
    if (value is Map) {
      return value.entries.where((e) => _showable(e.value)).map((e) => '${prettyKey(e.key.toString())}: ${_flat(e.value)}').join('; ');
    }
    final raw = text(value);
    return raw == raw.toUpperCase() && raw.contains('_') ? prettyEnum(raw) : raw;
  }

  /// "vehicleRegistration" becomes "Vehicle registration".
  String prettyKey(String key) {
    final spaced = key.replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}').toLowerCase();
    return spaced.isEmpty ? spaced : '${spaced[0].toUpperCase()}${spaced.substring(1)}';
  }

  Widget _group(BuildContext context, String title, List<Widget> rows) {
    final p = context.palette;
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          ...rows,
        ],
      ),
    );
  }

  Widget _docCard(BuildContext context, Json doc, {required bool canDecide}) {
    final p = context.palette;
    final review = text(doc['reviewStatus']);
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
                Expanded(
                  child: Text(
                    text(doc['typeLabel']).isEmpty ? prettyEnum(text(doc['type'])) : text(doc['typeLabel']),
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
                Pill(text(doc['reviewStatusLabel']).isEmpty ? prettyEnum(review) : text(doc['reviewStatusLabel']), color: tone),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              [
                text(doc['fileName']),
                text(doc['sizeLabel']),
                if (text(doc['documentNumber']).isNotEmpty) 'No. ${text(doc['documentNumber'])}',
                if (doc['expiryDate'] != null) 'expires ${text(doc['expiryDate'])}',
              ].where((s) => s.isNotEmpty).join(', '),
              style: TextStyle(color: p.textMuted, fontSize: 12),
            ),
            if (text(doc['reviewNote']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Note: ${text(doc['reviewNote'])}', style: TextStyle(color: p.textMuted, fontSize: 12)),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () => viewDocument(context, ref, doc),
                  icon: const Icon(Icons.open_in_full, size: 16),
                  label: const Text('View'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await downloadTo(ref, text(doc['fileUrl']), text(doc['fileName']).isEmpty ? 'document' : text(doc['fileName']));
                    } catch (e) {
                      Helpers.showToast(failureMessage(e), isError: true);
                    }
                  },
                  icon: const Icon(Icons.download_outlined, size: 16),
                  label: const Text('Download'),
                ),
                if (canDecide) ...[
                  OutlinedButton(
                    onPressed: _busy || review == 'VERIFIED' ? null : () => _reviewDocument(doc, 'VERIFIED'),
                    child: const Text('Verify'),
                  ),
                  OutlinedButton(
                    onPressed: _busy || review == 'REJECTED' ? null : () => _reviewDocument(doc, 'REJECTED'),
                    child: const Text('Needs replacing'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
