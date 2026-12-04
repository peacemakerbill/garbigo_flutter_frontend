import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart' show Pill;
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// What each payment provider is called, what to draw for it and the path that checks only that provider.
class _Provider {
  const _Provider(this.code, this.label, this.icon, this.path);

  final String code;
  final String label;
  final IconData icon;
  final String path;
}

const List<_Provider> _providers = [
  _Provider('MPESA', 'M-Pesa', Icons.phone_iphone, 'mpesa'),
  _Provider('STRIPE', 'Stripe', Icons.credit_card, 'stripe'),
  _Provider('PAYPAL', 'PayPal', Icons.account_balance_outlined, 'paypal'),
  _Provider('FLUTTERWAVE', 'Flutterwave', Icons.public, 'flutterwave'),
  _Provider('NOWPAYMENTS', 'Crypto (NOWPayments)', Icons.currency_bitcoin, 'nowpayments'),
];

String _words(String raw) {
  final spaced = raw
      .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .trim()
      .toLowerCase();
  if (spaced.isEmpty) return raw;
  return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
}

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

  Future<void> _checkOne(_Provider provider) async {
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final source = _view == _View.live ? _live : _saved;
    final answered = _live.values.where((r) => (r['status'] ?? '').toString() == 'AVAILABLE').length;
    final waiting = _live.values.where((r) => (r['status'] ?? '').toString() == 'PENDING_ASYNC').length;
    final failed = _live.values.where((r) => (r['status'] ?? '').toString() == 'ERROR').length;

    final cards = <Widget>[
      for (final provider in _providers)
        if (source.containsKey(provider.code) || _view == _View.live)
          _BalanceCard(
            provider: provider,
            row: source[provider.code],
            saved: _view == _View.saved,
            loading: _checking.contains(provider.code) || (_loadingAll && _view == _View.live && !_live.containsKey(provider.code)),
            watching: _view == _View.live && (_watch?.isActive ?? false) && provider.code == 'MPESA',
            onRefresh: () => _checkOne(provider),
            onHistory: () => _showHistory(provider),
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
            children: [
              StatTile(
                label: 'Answered',
                value: '$answered of ${_providers.length}',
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
            _EvenGrid(minWidth: 330, spacing: 14, children: cards),
        ],
      ),
    );
  }

  Future<void> _showHistory(_Provider provider) {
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

/// Lays cards in rows where every card in a row is as tall as the tallest, so the grid stays tidy whatever each card
/// holds.
class _EvenGrid extends StatelessWidget {
  const _EvenGrid({required this.children, required this.minWidth, required this.spacing});

  final List<Widget> children;
  final double minWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final columns = ((box.maxWidth + spacing) / (minWidth + spacing)).floor().clamp(1, 4);
        final rows = <Widget>[];
        for (var start = 0; start < children.length; start += columns) {
          final slice = children.skip(start).take(columns).toList();
          rows.add(
            Padding(
              padding: EdgeInsets.only(bottom: spacing),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < columns; i++) ...[
                      if (i > 0) SizedBox(width: spacing),
                      Expanded(child: i < slice.length ? slice[i] : const SizedBox.shrink()),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.provider,
    required this.row,
    required this.saved,
    required this.loading,
    required this.watching,
    required this.onRefresh,
    required this.onHistory,
  });

  final _Provider provider;
  final Json? row;
  final bool saved;
  final bool loading;
  final bool watching;
  final VoidCallback onRefresh;
  final VoidCallback onHistory;

  String get _status => (row?['status'] ?? '').toString();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = _status;
    final Color tone = switch (status) {
      'AVAILABLE' => p.success,
      'PENDING_ASYNC' => p.warning,
      'ERROR' => p.danger,
      _ => p.textMuted,
    };
    final pill = switch (status) {
      'AVAILABLE' => 'Available',
      'PENDING_ASYNC' => 'Waiting for answer',
      'ERROR' => 'Problem',
      _ => loading ? 'Checking' : 'No data',
    };
    final dynamic stamp;
    if (saved) {
      stamp = row?['lastUpdated'];
    } else {
      stamp = row?['fetchedAt'];
    }
    final when = DateTime.tryParse((stamp ?? '').toString())?.toLocal();

    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(3.0, 12.0).toDouble()),
                ),
                child: Icon(provider.icon, color: p.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  provider.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textStrong,
                    fontFamily: p.displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ),
              Pill(pill, color: tone),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(child: _body(context, p, status, tone)),
          const SizedBox(height: 14),
          Divider(height: 1, color: p.outline),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  when == null ? (saved ? 'Never saved' : 'Not checked yet') : '${saved ? 'Saved' : 'Checked'} ${formatWhen(when)}',
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
              ),
              TextButton.icon(
                onPressed: onHistory,
                icon: const Icon(Icons.history, size: 17),
                label: const Text('History'),
              ),
              TextButton.icon(
                onPressed: loading ? null : onRefresh,
                icon: loading
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(status == 'PENDING_ASYNC' ? Icons.notifications_none : Icons.refresh, size: 17),
                label: Text(provider.code == 'MPESA' ? 'Ask again' : 'Check'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, GarbigoPalette p, String status, Color tone) {
    if (row == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(
          loading ? 'Asking the provider.' : 'No balance on record yet.',
          style: TextStyle(color: p.textMuted, height: 1.4),
        ),
      );
    }
    if (status == 'ERROR') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoBanner(
            message: (row?['message'] ?? 'The provider did not answer.').toString(),
            icon: Icons.error_outline,
            tone: p.danger,
          ),
        ],
      );
    }
    if (status == 'PENDING_ASYNC') {
      final id = (row?['conversationId'] ?? '').toString();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Safaricom sends the balance back a moment after you ask. This card fills in by itself when it arrives.',
            style: TextStyle(color: p.textStrong, height: 1.45, fontSize: 13.5),
          ),
          if (watching) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 8),
                Text('Waiting for the answer', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
              ],
            ),
          ],
          if (id.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Reference', style: TextStyle(color: p.textMuted, fontSize: 11.5)),
            SelectableText(id, style: TextStyle(color: p.textStrong, fontSize: 12.5)),
          ],
        ],
      );
    }
    final balances = (row?['balances'] as List? ?? const []).whereType<Map>().toList();
    if (balances.isEmpty) {
      return Text('No balance on record.', style: TextStyle(color: p.textMuted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < balances.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          _CurrencyBlock(entry: balances[i]),
        ],
      ],
    );
  }
}

/// One currency: the main figure large, the others as quiet rows.
class _CurrencyBlock extends StatelessWidget {
  const _CurrencyBlock({required this.entry});

  final Map entry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currency = (entry['currency'] ?? '').toString();
    final amounts = <String, double>{};
    final raw = entry['amounts'];
    if (raw is Map) {
      raw.forEach((key, value) => amounts[key.toString()] = asDouble(value));
    }
    if (amounts.isEmpty) return const SizedBox.shrink();
    final mainKey = amounts.keys.firstWhere(
      (k) => k.toLowerCase().contains('available'),
      orElse: () => amounts.keys.first,
    );
    final others = amounts.entries.where((e) => e.key != mainKey).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_words(mainKey)}  ${currency.toUpperCase()}'.toUpperCase(),
          style: TextStyle(color: p.textMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatMoney(amounts[mainKey] ?? 0, currency.toUpperCase()),
            style: TextStyle(
              color: p.textStrong,
              fontFamily: p.displayFont,
              fontWeight: FontWeight.w700,
              fontSize: 26,
              letterSpacing: -0.5,
            ),
          ),
        ),
        for (final e in others)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(
              children: [
                Expanded(child: Text(_words(e.key), style: TextStyle(color: p.textMuted, fontSize: 13))),
                Text(
                  formatMoney(e.value, currency.toUpperCase()),
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _HistoryPanel extends ConsumerStatefulWidget {
  const _HistoryPanel({required this.provider});

  final _Provider provider;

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
          lines.add('${_words(e.key.toString())}: ${formatMoney(asDouble(e.value), currency)}');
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
            Pill(status == 'PENDING_ASYNC' ? 'Waiting' : _words(status), color: tone),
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
