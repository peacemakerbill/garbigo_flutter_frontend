import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// A running clock in seconds that never wraps. Every texture and illustration reads it, so nothing jumps when a
/// loop ends. It stands still when the system asks for reduced motion.
class AnimatedClock extends StatefulWidget {
  const AnimatedClock({
    super.key,
    required this.builder,
    this.stillAt = 7.0,
  });

  final Widget Function(BuildContext context, ValueListenable<double> time)
      builder;

  /// The moment shown when animation is switched off.
  final double stillAt;

  @override
  State<AnimatedClock> createState() => _AnimatedClockState();
}

class _AnimatedClockState extends State<AnimatedClock>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier<double>(0);
  double _origin = 0;

  @override
  void initState() {
    super.initState();
    _origin = widget.stillAt;
    _time.value = widget.stillAt;
    _ticker = createTicker((elapsed) {
      _time.value = _origin + elapsed.inMicroseconds / 1000000.0;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      if (_ticker.isActive) _ticker.stop();
      _time.value = widget.stillAt;
    } else if (!_ticker.isActive) {
      _origin = _time.value;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _time);
}
