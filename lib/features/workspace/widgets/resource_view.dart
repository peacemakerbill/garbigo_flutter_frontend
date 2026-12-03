import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/glass_card.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// One labelled value shown on a record card. Empty values are skipped.
class FieldSpec {
  const FieldSpec(this.label, this.read);

  factory FieldSpec.key(String label, String key) =>
      FieldSpec(label, (row) => displayValue(row[key]));

  factory FieldSpec.money(String label, String key, {String currencyKey = 'currency'}) =>
      FieldSpec(label, (row) {
        final raw = row[key];
        if (raw == null) return '';
        final currency = (row[currencyKey] ?? 'KES').toString();
        return money(raw, currency);
      });

  final String label;
  final String Function(Json row) read;
}

/// How a row from the server is drawn.
class RecordSpec {
  const RecordSpec({
    required this.title,
    this.subtitle,
    this.badgeKeys = const [],
    this.fields = const [],
    this.icon = Icons.receipt_long_outlined,
    this.onOpen,
  });

  final String Function(Json row) title;
  final String Function(Json row)? subtitle;
  final List<String> badgeKeys;
  final List<FieldSpec> fields;
  final IconData icon;
  final void Function(BuildContext context, Json row)? onOpen;
}

class Choice {
  const Choice(this.value, this.label);
  final String value;
  final String label;
}

enum PromptKind { text, multiline, number, choice }

/// One input collected before an action runs.
class PromptField {
  const PromptField({
    required this.name,
    required this.label,
    this.kind = PromptKind.text,
    this.options = const [],
    this.loader,
    this.required = true,
    this.inBody = false,
    this.initial,
    this.hint,
  });

  final String name;
  final String label;
  final PromptKind kind;
  final List<Choice> options;
  final Future<List<Choice>> Function(WidgetRef ref)? loader;
  final bool required;
  final bool inBody;
  final String? initial;
  final String? hint;
}

/// A button on a record card that calls the service.
class RowAction {
  const RowAction({
    required this.label,
    required this.icon,
    required this.method,
    required this.path,
    this.fields = const [],
    this.confirm,
    this.danger = false,
    this.visible,
    this.fixedBody,
    this.fixedQuery,
    this.successMessage,
    this.client,
  });

  final String label;
  final IconData icon;
  final String method;
  final String Function(Json row) path;
  final List<PromptField> fields;
  final String? confirm;
  final bool danger;
  final bool Function(Json row)? visible;
  final Json Function(Json row)? fixedBody;
  final Json Function(Json row)? fixedQuery;
  final String? successMessage;

  /// Defaults to the list's own client.
  final Provider<Dio>? client;
}

/// A dropdown or text filter above the list; its value becomes a query parameter.
class FilterSpec {
  const FilterSpec({
    required this.name,
    required this.label,
    this.options = const [],
    this.initial,
    this.numeric = false,
  });

  final String name;
  final String label;
  final List<Choice> options;
  final String? initial;
  final bool numeric;
}

class ResourceListView extends ConsumerStatefulWidget {
  const ResourceListView({
    super.key,
    required this.title,
    this.subtitle,
    required this.client,
    required this.path,
    required this.record,
    this.query = const {},
    this.filters = const [],
    this.actions = const [],
    this.paged = true,
    this.pageSize = 20,
    this.headerButtons = const [],
    this.emptyTitle = 'Nothing here yet',
    this.emptyMessage,
    this.autoLoad = true,
  });

  final String title;
  final String? subtitle;
  final Provider<Dio> client;
  final String path;
  final RecordSpec record;
  final Json query;
  final List<FilterSpec> filters;
  final List<RowAction> actions;
  final bool paged;
  final int pageSize;
  final List<Widget> headerButtons;
  final String emptyTitle;
  final String? emptyMessage;
  final bool autoLoad;

  @override
  ConsumerState<ResourceListView> createState() => ResourceListViewState();
}

class ResourceListViewState extends ConsumerState<ResourceListView> {
  final List<Json> _rows = [];
  final Map<String, String> _filterValues = {};
  final Map<String, TextEditingController> _filterControllers = {};
  int _page = 0;
  bool _more = false;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final filter in widget.filters) {
      _filterValues[filter.name] = filter.initial ?? '';
      if (filter.options.isEmpty) {
        _filterControllers[filter.name] =
            TextEditingController(text: filter.initial ?? '');
      }
    }
    if (widget.autoLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) => reload());
    }
  }

  @override
  void dispose() {
    for (final controller in _filterControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final body = await _fetch(0);
      final items = extractItems(body);
      if (!mounted) return;
      setState(() {
        _rows
          ..clear()
          ..addAll(items);
        _page = 0;
        _more = widget.paged &&
            hasMorePages(body, 0, widget.pageSize, items.length);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = failureMessage(e);
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_more) return;
    setState(() => _loadingMore = true);
    try {
      final next = _page + 1;
      final body = await _fetch(next);
      final items = extractItems(body);
      if (!mounted) return;
      setState(() {
        _rows.addAll(items);
        _page = next;
        _more = hasMorePages(body, next, widget.pageSize, items.length);
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  Future<dynamic> _fetch(int page) {
    final query = <String, dynamic>{...widget.query};
    _filterValues.forEach((key, value) {
      if (value.trim().isNotEmpty) query[key] = value.trim();
    });
    if (widget.paged) {
      query['page'] = page;
      query['size'] = widget.pageSize;
    }
    return sendRequest(ref.read(widget.client), 'GET', widget.path, query: query);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RefreshIndicator(
      color: p.primary,
      onRefresh: reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PanelTitle(title: widget.title, subtitle: widget.subtitle),
              ),
              ...widget.headerButtons,
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loading ? null : reload,
                icon: Icon(Icons.refresh, color: p.textStrong),
              ),
            ],
          ),
          if (widget.filters.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildFilters(context),
          ],
          const SizedBox(height: 12),
          if (_loading && _rows.isEmpty)
            const LoadingPane()
          else if (_error != null && _rows.isEmpty)
            ErrorPane(message: _error!, onRetry: reload)
          else if (_rows.isEmpty)
            EmptyPane(title: widget.emptyTitle, message: widget.emptyMessage)
          else ...[
            for (var i = 0; i < _rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Reveal(
                  delay: Duration(milliseconds: (i % 8) * 40),
                  child: _RecordCard(
                    row: _rows[i],
                    spec: widget.record,
                    actions: widget.actions,
                    onAction: _runAction,
                  ),
                ),
              ),
            if (_more)
              Center(
                child: OutlinedButton(
                  onPressed: _loadingMore ? null : _loadMore,
                  child: _loadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Load more'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        for (final filter in widget.filters)
          SizedBox(
            width: 190,
            child: filter.options.isNotEmpty
                ? DropdownButtonFormField<String>(
                    initialValue: _filterValues[filter.name]!.isEmpty
                        ? ''
                        : _filterValues[filter.name],
                    isExpanded: true,
                    decoration: InputDecoration(labelText: filter.label),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Any')),
                      for (final option in filter.options)
                        DropdownMenuItem(
                          value: option.value,
                          child: Text(option.label),
                        ),
                    ],
                    onChanged: (value) {
                      _filterValues[filter.name] = value ?? '';
                      reload();
                    },
                  )
                : TextField(
                    controller: _filterControllers[filter.name],
                    keyboardType: filter.numeric
                        ? const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          )
                        : TextInputType.text,
                    decoration: InputDecoration(labelText: filter.label),
                    onSubmitted: (value) {
                      _filterValues[filter.name] = value;
                      reload();
                    },
                  ),
          ),
        if (widget.filters.any((f) => f.options.isEmpty))
          FilledButton.icon(
            onPressed: () {
              for (final filter in widget.filters) {
                final controller = _filterControllers[filter.name];
                if (controller != null) {
                  _filterValues[filter.name] = controller.text;
                }
              }
              reload();
            },
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.onPrimary,
            ),
            icon: const Icon(Icons.search),
            label: const Text('Apply'),
          ),
      ],
    );
  }

  Future<void> _runAction(RowAction action, Json row) async {
    var values = const <String, String>{};
    if (action.fields.isNotEmpty) {
      final answered = await showPromptDialog(
        context,
        ref,
        title: action.label,
        fields: action.fields,
      );
      if (answered == null) return;
      values = answered;
    } else if (action.confirm != null) {
      final ok = await confirmDialog(
        context,
        title: action.label,
        message: action.confirm!,
        danger: action.danger,
      );
      if (!ok) return;
    }

    final query = <String, dynamic>{...?action.fixedQuery?.call(row)};
    final body = <String, dynamic>{...?action.fixedBody?.call(row)};
    for (final field in action.fields) {
      final raw = values[field.name] ?? '';
      if (raw.isEmpty) continue;
      dynamic value = raw;
      if (field.kind == PromptKind.number) {
        value = num.tryParse(raw) ?? raw;
      }
      if (field.inBody) {
        body[field.name] = value;
      } else {
        query[field.name] = value;
      }
    }

    try {
      final dio = ref.read(action.client ?? widget.client);
      await sendRequest(
        dio,
        action.method,
        action.path(row),
        query: query,
        body: body.isEmpty ? null : body,
      );
      Helpers.showToast(action.successMessage ?? '${action.label} done');
      await reload();
    } catch (e) {
      Helpers.showToast(failureMessage(e), isError: true);
    }
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.row,
    required this.spec,
    required this.actions,
    required this.onAction,
  });

  final Json row;
  final RecordSpec spec;
  final List<RowAction> actions;
  final Future<void> Function(RowAction action, Json row) onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final subtitle = spec.subtitle?.call(row) ?? '';
    final visibleActions = actions
        .where((a) => a.visible == null || a.visible!(row))
        .toList(growable: false);
    final details = <MapEntry<String, String>>[];
    for (final field in spec.fields) {
      final value = field.read(row);
      if (value.trim().isNotEmpty) details.add(MapEntry(field.label, value));
    }

    return GlassCard(
      padding: const EdgeInsets.all(16),
      onTap: spec.onOpen == null ? null : () => spec.onOpen!(context, row),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint(p.primary, 0.14),
                  borderRadius: BorderRadius.circular(p.radius * 0.8),
                ),
                child: Icon(spec.icon, color: p.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.title(row),
                      style: TextStyle(
                        color: p.textStrong,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle,
                          style: TextStyle(color: p.textMuted, fontSize: 12.5),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  for (final key in spec.badgeKeys)
                    if ((row[key] ?? '').toString().isNotEmpty)
                      StatusBadge(status: row[key].toString()),
                ],
              ),
            ],
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                for (final entry in details)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          entry.key,
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                        Text(
                          entry.value,
                          style: TextStyle(
                            color: p.textStrong,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (visibleActions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final action in visibleActions)
                  OutlinedButton.icon(
                    onPressed: () => onAction(action, row),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: action.danger ? p.danger : p.primary,
                      side: BorderSide(
                        color: tint(action.danger ? p.danger : p.primary, 0.6),
                      ),
                    ),
                    icon: Icon(action.icon, size: 18),
                    label: Text(action.label),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  bool danger = false,
}) async {
  final p = context.palette;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: danger ? p.danger : p.primary,
            foregroundColor: p.onPrimary,
          ),
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Asks for the fields an action needs. Returns null when cancelled.
Future<Map<String, String>?> showPromptDialog(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required List<PromptField> fields,
}) {
  return showDialog<Map<String, String>>(
    context: context,
    builder: (dialogContext) => _PromptDialog(title: title, fields: fields, ref: ref),
  );
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.fields,
    required this.ref,
  });

  final String title;
  final List<PromptField> fields;
  final WidgetRef ref;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String> _choices = {};
  final Map<String, List<Choice>> _loaded = {};
  final Map<String, bool> _loading = {};
  String? _problem;

  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      if (field.kind == PromptKind.choice) {
        _choices[field.name] = field.initial ?? '';
        if (field.loader != null) {
          _loading[field.name] = true;
          field.loader!(widget.ref).then((options) {
            if (!mounted) return;
            setState(() {
              _loaded[field.name] = options;
              _loading[field.name] = false;
            });
          }).catchError((Object e) {
            if (!mounted) return;
            setState(() {
              _loaded[field.name] = const [];
              _loading[field.name] = false;
              _problem = failureMessage(e);
            });
          });
        }
      } else {
        _controllers[field.name] = TextEditingController(text: field.initial ?? '');
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final values = <String, String>{};
    for (final field in widget.fields) {
      final raw = field.kind == PromptKind.choice
          ? (_choices[field.name] ?? '')
          : (_controllers[field.name]?.text.trim() ?? '');
      if (field.required && raw.isEmpty) {
        setState(() => _problem = '${field.label} is required.');
        return;
      }
      if (field.kind == PromptKind.number &&
          raw.isNotEmpty &&
          num.tryParse(raw) == null) {
        setState(() => _problem = '${field.label} must be a number.');
        return;
      }
      values[field.name] = raw;
    }
    Navigator.of(context).pop(values);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final field in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildField(field),
                ),
              if (_problem != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_problem!, style: TextStyle(color: p.danger)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
          ),
          child: const Text('Continue'),
        ),
      ],
    );
  }

  Widget _buildField(PromptField field) {
    if (field.kind == PromptKind.choice) {
      if (_loading[field.name] == true) {
        return const Padding(
          padding: EdgeInsets.all(8),
          child: LinearProgressIndicator(),
        );
      }
      final options = field.loader != null
          ? (_loaded[field.name] ?? const <Choice>[])
          : field.options;
      final current = _choices[field.name] ?? '';
      return DropdownButtonFormField<String>(
        initialValue: options.any((o) => o.value == current) ? current : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: field.label, helperText: field.hint),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option.value, child: Text(option.label)),
        ],
        onChanged: (value) => setState(() => _choices[field.name] = value ?? ''),
      );
    }
    return TextField(
      controller: _controllers[field.name],
      minLines: field.kind == PromptKind.multiline ? 3 : 1,
      maxLines: field.kind == PromptKind.multiline ? 5 : 1,
      keyboardType: field.kind == PromptKind.number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: field.label, helperText: field.hint),
    );
  }
}
