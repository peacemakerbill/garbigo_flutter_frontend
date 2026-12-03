import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Loads a bundle of data once, shows a spinner or an error, supports pull to refresh.
class AsyncPage extends ConsumerStatefulWidget {
  const AsyncPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.load,
    required this.builder,
  });

  final String title;
  final String? subtitle;
  final Future<Map<String, dynamic>> Function(WidgetRef ref) load;
  final Widget Function(BuildContext context, Map<String, dynamic> data) builder;

  @override
  ConsumerState<AsyncPage> createState() => _AsyncPageState();
}

class _AsyncPageState extends ConsumerState<AsyncPage> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.load(ref);
      if (!mounted) return;
      setState(() {
        _data = data;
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
    return RefreshIndicator(
      color: p.primary,
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          Row(
            children: [
              Expanded(
                child: PanelTitle(title: widget.title, subtitle: widget.subtitle),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loading ? null : _reload,
                icon: Icon(Icons.refresh, color: p.textStrong),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading && _data == null)
            const LoadingPane()
          else if (_error != null && _data == null)
            ErrorPane(message: _error!, onRetry: _reload)
          else if (_data != null)
            widget.builder(context, _data!),
        ],
      ),
    );
  }
}

/// Runs a request and returns null instead of throwing, for panels that
/// should still render when one service says no (a role without access).
Future<dynamic> tryRequest(
  WidgetRef ref,
  Provider<Dio> provider,
  String path, {
  Map<String, dynamic>? query,
}) async {
  try {
    return await sendRequest(ref.read(provider), 'GET', path, query: query);
  } catch (_) {
    return null;
  }
}
