import 'dart:async';

import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';
import 'package:material_ui/material_ui.dart';

/// The card that asks for a yes before the assistant changes anything. It shows exactly what will happen, counts down
/// to the moment the request lapses, and for money asks for a tick as well. The assistant cannot press these buttons.
class AiConfirmCard extends StatefulWidget {
  const AiConfirmCard({
    super.key,
    required this.pending,
    required this.state,
    required this.onConfirm,
    required this.onCancel,
  });

  final AiPending pending;
  final AiPendingState state;
  final void Function(bool acknowledged) onConfirm;
  final VoidCallback onCancel;

  @override
  State<AiConfirmCard> createState() => _AiConfirmCardState();
}

class _AiConfirmCardState extends State<AiConfirmCard> {
  Timer? _tick;
  bool _ticked = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (widget.state == AiPendingState.open) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Duration get _left => widget.pending.expiresAt.difference(DateTime.now());

  String _clock(Duration d) {
    final seconds = d.inSeconds < 0 ? 0 : d.inSeconds;
    final minutes = seconds ~/ 60;
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$rest';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pending = widget.pending;
    final money = pending.isMoney;
    final accent = money ? p.warning : p.primary;
    final lapsed = widget.state == AiPendingState.expired || (widget.state == AiPendingState.open && _left.isNegative);
    final open = widget.state == AiPendingState.open && !lapsed;
    final working = widget.state == AiPendingState.working;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(p.radius),
        border: Border.all(color: tint(accent, 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: tint(accent, 0.12),
              borderRadius: BorderRadius.vertical(top: Radius.circular(p.radius)),
            ),
            child: Row(
              children: [
                Icon(money ? Icons.payments_outlined : Icons.fact_check_outlined, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    money ? 'Please check this payment' : 'Please check this change',
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
                if (open)
                  Text(
                    'Lapses in ${_clock(_left)}',
                    style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pending.summary,
                  style: TextStyle(color: p.textStrong, fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.4),
                ),
                if (pending.details.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (final d in pending.details)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 118,
                            child: Text(d.label, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                          ),
                          Expanded(
                            child: SelectableText(
                              d.value,
                              style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                if (open && pending.requiresAcknowledgement)
                  InkWell(
                    onTap: () => setState(() => _ticked = !_ticked),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Checkbox(value: _ticked, onChanged: (v) => setState(() => _ticked = v ?? false)),
                          Expanded(
                            child: Text(
                              'I checked the amount and who it goes to. Money that has been sent may not come back.',
                              style: TextStyle(color: p.textStrong, fontSize: 12.5, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (open) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: (pending.requiresAcknowledgement && !_ticked) ? null : () => widget.onConfirm(_ticked),
                        icon: const Icon(Icons.check, size: 18),
                        label: Text(money ? 'Confirm payment' : 'Confirm'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: widget.onCancel,
                        style: OutlinedButton.styleFrom(side: BorderSide(color: p.outline)),
                        child: const Text('Not now'),
                      ),
                    ],
                  ),
                ] else
                  _Outcome(state: lapsed ? AiPendingState.expired : widget.state, working: working),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Outcome extends StatelessWidget {
  const _Outcome({required this.state, required this.working});

  final AiPendingState state;
  final bool working;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    late final IconData icon;
    late final String text;
    late final Color color;
    switch (state) {
      case AiPendingState.working:
        icon = Icons.hourglass_top;
        text = 'Working on it';
        color = p.textMuted;
      case AiPendingState.done:
        icon = Icons.check_circle_outline;
        text = 'Done';
        color = p.success;
      case AiPendingState.failed:
        icon = Icons.error_outline;
        text = 'This did not go through';
        color = p.danger;
      case AiPendingState.cancelled:
        icon = Icons.block;
        text = 'Cancelled, nothing was changed';
        color = p.textMuted;
      case AiPendingState.expired:
        icon = Icons.timer_off_outlined;
        text = 'This request lapsed. Ask again if you still want it.';
        color = p.textMuted;
      case AiPendingState.open:
        icon = Icons.hourglass_top;
        text = '';
        color = p.textMuted;
    }
    return Row(
      children: [
        if (working)
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.primary))
        else
          Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600))),
      ],
    );
  }
}
