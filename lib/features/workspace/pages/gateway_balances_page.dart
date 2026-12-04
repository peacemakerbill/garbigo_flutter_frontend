import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/export/export_dialog.dart';
import 'package:garbigo_frontend/core/export/export_models.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart' show Pill;
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/gateway_card.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

enum _View { live, saved }

/// The platform's own money at each payment provider. Every provider gets a card of the same shape with its main
/// figure large, the other figures underneath and what it can do next. M-Pesa answers a moment later by callback, so
/// its card says so and watches for the answer.
class GatewayBalancesPage extends ConsumerStatefulWidget {
  const GatewayBalancesPage({super.key});

  @override
  ConsumerState<GatewayBalancesPage> createState() => _GatewayBalancesPageState();
}

class _GatewayBalancesPageState extends ConsumerState<GatewayBalancesPage> {
  _View _view = _View.live;
  final Map<String, Json> _live = <String, Json>{};
  final Map<String, Json> _saved = <String, Json>{};
  final Set<String> _checking = <String>{};
  DateTime? _checkedAt;
  bool _loadingAll = false;
  String? _error;
  Timer? _watch;
  int _watchTicks = 0;

  Dio get _dio => ref.read(walletDioProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSaved();
      _checkAll();
    });
  }

  @override
  void dispose() {
    _watch?.cancel();
    super.dispose();
  }

  Future<void> _checkAll() async {
    setState(() {
      _loadingAll = true;
      _error = null;
    });
    try {
      final body = await sendRequest(_dio, 'GET', '/admin/gateway-balances');
      if (!mounted) return;
      final rows = extractItems(body);
      setState(() {
        for (final row in rows) {
          _live[(row['provider'] ?? '').toString().toUpperCase()] = row;
        }
        _checkedAt = DateTime.now();
        _loadingAll = false;
      });
      if (rows.any((r) => (r['status'] ?? '').toString() == 'PENDING_ASYNC')) _startWatching();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingAll = false;
        _error = failureMessage(e);
      });
    }
  }

  Future<void> _checkOne(GatewayKind provider) async {
    setState(() => _checking.add(provider.code));
    try {
      final body = await sendRequest(_dio, 'GET', '/admin/gateway-balances/${provider.path}');
      if (!mounted) return;
      final row = asJson(body);
      setState(() {
        _live[provider.code] = row;
        _checkedAt = DateTime.now();
      });
      if ((row['status'] ?? '').toString() == 'PENDING_ASYNC') _startWatching();
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _checking.remove(provider.code));
    }
  }

  Future<void> _loadSaved() async {
    try {
      final body = await sendRequest(_dio, 'GET', '/admin/gateway-balances/saved');
      if (!mounted) return;
      setState(() {
        for (final row in extractItems(body)) {
          _saved[(row['provider'] ?? '').toString().toUpperCase()] = row;
        }
      });
    } catch (_) {}
  }

  /// M-Pesa sends the balance back on a callback. This looks at the saved copy every few seconds until it arrives.
  void _startWatching() {
    _watch?.cancel();
    _watchTicks = 0;
    _watch = Timer.periodic(const Duration(seconds: 6), (timer) async {
      _watchTicks++;
      await _loadSaved();
      final saved = _saved['MPESA'];
      final answered = saved != null && (saved['status'] ?? '').toString() == 'AVAILABLE';
      if (answered || _watchTicks >= 10 || !mounted) timer.cancel();
      if (answered && mounted) {
        final live = _live['MPESA'];
        setState(() => _live['MPESA'] = {...?live, ...saved});
      }
    });
  }

  ExportTable _exportTable(Map<String, Json> source) {
    final rows = <Json>[];
    for (final kind in gatewayKinds) {
      final row = source[kind.code];
      if (row == null) continue;
      final blocks = (row['balances'] as List? ?? const []).whereType<Map>();
      var any = false;
      for (final entry in blocks) {
        final amounts = entry['amounts'];
        if (amounts is! Map) continue;
        for (final e in amounts.entries) {
          any = true;
          rows.add({
            'provider': kind.label,
            'status': (row['status'] ?? '').toString(),
            'currency': (entry['currency'] ?? '').toString().toUpperCase(),
            'figure': gatewayWords(e.key.toString()),
            'amount': e.value is num ? e.value : num.tryParse(e.value.toString()),
            'when': displayValue(_view == _View.saved ? row['lastUpdated'] : row['fetchedAt']),
            'note': (row['message'] ?? '').toString(),
          });
        }
      }
      if (!any) {
        rows.add({
          'provider': kind.label,
          'status': (row['status'] ?? '').toString(),
          'currency': '',
          'figure': '',
          'amount': null,
          'when': displayValue(_view == _View.saved ? row['lastUpdated'] : row['fetchedAt']),
          'note': (row['message'] ?? '').toString(),
        });
      }
    }
    return exportTableFromMaps(
      title: 'Gateway balances',
      subtitle: _view == _View.saved ? 'Last saved check' : 'Live check',
      fileStem: 'gateway-balances',
      rows: rows,
      fields: [
        ExportField('Provider', (r) => r['provider']),
        ExportField('Status', (r) => r['status']),
        ExportField('Currency', (r) => r['currency']),
        ExportField('Figure', (r) => r['figure']),
        ExportField('Amount', (r) => r['amount'], numeric: true),
        ExportField('Checked', (r) => r['when']),
        ExportField('Note', (r) => r['note']),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final source = _view == _View.live ? _live : _saved;
    final answered = _live.values.where((r) => (r['status'] ?? '').toString() == 'AVAILABLE').length;
    final waiting = _live.values.where((r) => (r['status'] ?? '').toString() == 'PENDING_ASYNC').length;
    final failed = _live.values.where((r) => (r['status'] ?? '').toString() == 'ERROR').length;

    final cards = <Widget>[
      for (final provider in gatewayKinds)
        if (source.containsKey(provider.code) || _view == _View.live)
          GatewayCard(
            kind: provider,
            row: source[provider.code],
            saved: _view == _View.saved,
            loading: _checking.contains(provider.code) || (_loadingAll && _view == _View.live && !_live.containsKey(provider.code)),
            onTap: () => showGatewayDetails(
              context,
              kind: provider,
              row: source[provider.code],
              saved: _view == _View.saved,
              onCheck: () => _checkOne(provider),
              onHistory: () => _showHistory(provider),
            ),
          ),
    ];

    return RefreshIndicator(
      color: p.primary,
      onRefresh: () async {
        await _loadSaved();
        if (_view == _View.live) await _checkAll();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 48),
        children: [
          Row(
            children: [
              const Expanded(
                child: PanelTitle(
                  title: 'Gateway balances',
                  subtitle: 'What Garbigo holds with each payment provider.',
                ),
              ),
              ExportButton(compact: true, label: 'Export balances', tableBuilder: () => _exportTable(source)),
              const SizedBox(width: 4),
              FilledButton.icon(
                onPressed: _loadingAll ? null : _checkAll,
                icon: _loadingAll
                    ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                    : const Icon(Icons.refresh, size: 18),
                label: const Text('Check all'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AdaptiveGrid(
            minTileWidth: 200,
            equalHeight: true,
            children: [
              StatTile(
                label: 'Answered',
                value: '$answered of ${gatewayKinds.length}',
                icon: Icons.check_circle_outline,
                tone: p.success,
                caption: _checkedAt == null ? 'Checking now' : 'Checked ${formatWhen(_checkedAt)}',
              ),
              StatTile(
                label: 'Waiting',
                value: '$waiting',
                icon: Icons.hourglass_top,
                tone: p.warning,
                caption: waiting == 0 ? 'Nothing pending' : 'M-Pesa answers by callback',
              ),
              StatTile(
                label: 'Problems',
                value: '$failed',
                icon: Icons.error_outline,
                tone: failed == 0 ? p.textMuted : p.danger,
                caption: failed == 0 ? 'All reachable' : 'See the red cards',
              ),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<_View>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _View.live, label: Text('Live check'), icon: Icon(Icons.bolt_outlined)),
              ButtonSegment(value: _View.saved, label: Text('Last saved'), icon: Icon(Icons.history)),
            ],
            selected: {_view},
            onSelectionChanged: (set) {
              setState(() => _view = set.first);
              if (_view == _View.saved) _loadSaved();
            },
          ),
          const SizedBox(height: 14),
          if (_error != null && _live.isEmpty && _view == _View.live)
            ErrorPane(message: _error!, onRetry: _checkAll)
          else if (cards.isEmpty)
            const EmptyPane(
              title: 'Nothing saved yet',
              message: 'A check is saved every time you run one.',
              icon: Icons.history,
            )
          else
            AdaptiveGrid(minTileWidth: 290, spacing: 14, children: cards),
        ],
      ),
    );
  }

  Future<void> _showHistory(GatewayKind provider) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
          child: _HistoryPanel(provider: provider),
        ),
      ),
    );
  }
}

class _HistoryPanel extends ConsumerStatefulWidget {
  const _HistoryPanel({required this.provider});

  final GatewayKind provider;

  @override
  ConsumerState<_HistoryPanel> createState() => _HistoryPanelState();
}

class _HistoryPanelState extends ConsumerState<_HistoryPanel> {
  List<Json> _rows = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final body = await sendRequest(
        ref.read(walletDioProvider),
        'GET',
        '/admin/gateway-balances/saved/${widget.provider.path}',
        query: {'page': 0, 'size': 30},
      );
      if (!mounted) return;
      setState(() {
        _rows = extractItems(body);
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${widget.provider.label} history',
                  style: TextStyle(
                    color: p.textStrong,
                    fontFamily: p.displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 19,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: p.textMuted),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.outline),
        Flexible(
          child: _loading
              ? const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
              : _error != null
                  ? Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: TextStyle(color: p.danger)))
                  : _rows.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text('No checks saved for this provider yet.', style: TextStyle(color: p.textMuted)),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(16),
                          itemCount: _rows.length,
                          separatorBuilder: (_, __) => Divider(height: 18, color: p.outline),
                          itemBuilder: (context, i) => _historyRow(context, _rows[i]),
                        ),
        ),
      ],
    );
  }

  Widget _historyRow(BuildContext context, Json row) {
    final p = context.palette;
    final status = (row['status'] ?? '').toString();
    final when = DateTime.tryParse((row['lastUpdated'] ?? '').toString())?.toLocal();
    final lines = <String>[];
    for (final entry in (row['balances'] as List? ?? const []).whereType<Map>()) {
      final currency = (entry['currency'] ?? '').toString().toUpperCase();
      final amounts = entry['amounts'];
      if (amounts is Map) {
        for (final e in amounts.entries) {
          lines.add('${gatewayWords(e.key.toString())}: ${formatMoney(asDouble(e.value), currency)}');
        }
      }
    }
    final tone = status == 'AVAILABLE' ? p.success : (status == 'ERROR' ? p.danger : p.warning);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                when == null ? '' : formatWhen(when),
                style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
            ),
            Pill(status == 'PENDING_ASYNC' ? 'Waiting' : gatewayWords(status), color: tone),
          ],
        ),
        if (lines.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(lines.join('\n'), style: TextStyle(color: p.textStrong, fontSize: 13, height: 1.45)),
        ],
        if ((row['message'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(row['message'].toString(), style: TextStyle(color: p.textMuted, fontSize: 12.5)),
        ],
      ],
    );
  }
}
