import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/export/export_dialog.dart';
import 'package:garbigo_frontend/core/export/export_models.dart';
import 'package:garbigo_frontend/core/geo/search_picker.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/record_details.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// One labelled value shown on a record card. Empty values are skipped.
class FieldSpec {
  const FieldSpec(this.label, this.read, {this.userKey});

  /// A person kept on the row only as an id. Shown as their picture and name, opens their profile card when pressed.
  /// Exports and search fall back to the name the row carries, or the end of the id.
  factory FieldSpec.user(String label, String key, {String? nameKey}) => FieldSpec(
        label,
        (row) {
          final id = (row[key] ?? '').toString();
          if (id.isEmpty) return '';
          final name = nameKey == null ? '' : (row[nameKey] ?? '').toString();
          return name.isNotEmpty ? name : '...${id.length <= 6 ? id : id.substring(id.length - 6)}';
        },
        userKey: key,
      );

  factory FieldSpec.key(String label, String key) =>
      FieldSpec(label, (row) => displayValue(row[key]));

  factory FieldSpec.money(String label, String key, {String currencyKey = 'currency'}) =>
      FieldSpec(label, (row) {
        final raw = row[key];
        if (raw == null) return '';
        final currency = (row[currencyKey] ?? 'USD').toString();
        return money(raw, currency);
      });

  final String label;
  final String Function(Json row) read;
  final String? userKey;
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
    this.avatarUserId,
    this.badgeLabel,
    this.notice,
    this.openOnTap = false,
  });

  final String Function(Json row) title;
  final String Function(Json row)? subtitle;
  final List<String> badgeKeys;
  final List<FieldSpec> fields;
  final IconData icon;
  final void Function(BuildContext context, Json row)? onOpen;

  /// For a record that is a person: the id to draw their picture from, in place of the icon, with their username and
  /// email under the name. The details come from their profile in the auth service.
  final String Function(Json row)? avatarUserId;

  /// Plain words for a badge, such as "Payment failed" instead of "Failed". Return null to keep the usual label.
  final String? Function(String key, Json row)? badgeLabel;

  /// An explanation drawn under the record's heading, on the card and in its details window, for a record that needs one,
  /// such as a payment that failed. [inDialog] is true in the details window. Return null for no explanation.
  final Widget? Function(BuildContext context, Json row, bool inDialog)? notice;

  /// Tapping the card goes straight to [onOpen] instead of first showing a details window. Use it when the record is a
  /// person and [onOpen] shows their profile, which already holds everything the window would.
  final bool openOnTap;
}

class Choice {
  const Choice(this.value, this.label, {this.subtitle, this.photo, this.personId, this.keywords = ''});
  final String value;
  final String label;

  /// Extra words that find this choice in the search list without being shown, such as a username or a request id.
  final String keywords;

  /// A second line under the label, such as a username and email.
  final String? subtitle;

  /// For a choice that is a person: their picture address (when the list has it) and their id. A picture is drawn in the
  /// search list, and looked up by [personId] when [photo] is empty.
  final String? photo;
  final String? personId;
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
    this.labelFor,
    this.visible,
    this.fixedBody,
    this.fixedQuery,
    this.successMessage,
    this.client,
    this.onFailure,
  });

  final String label;

  /// When set, the button reads differently depending on the row, such as Reassign once a collector is assigned.
  final String Function(Json row)? labelFor;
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

  /// Called with the error when the action is refused, in place of the short message at the bottom of the screen. Use it
  /// when the person needs to read and act on the reason.
  final Future<void> Function(BuildContext context, Object error)? onFailure;

  /// The text on the button for [row].
  String labelOf(Json row) => labelFor?.call(row) ?? label;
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
    this.searchable = true,
    this.exportable = true,
    this.enrich,
  });

  /// Runs on every page of rows right after it arrives, to add what the service did not send, such as the profile details
  /// of the people a row mentions. Search looks through what it adds.
  final Future<List<Json>> Function(WidgetRef ref, List<Json> rows)? enrich;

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

  /// Shows a search box that looks through every value of every record as the person types.
  final bool searchable;

  /// Shows the export button.
  final bool exportable;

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

  final TextEditingController _search = TextEditingController();
  final Map<String, Timer> _filterTimers = {};
  Timer? _searchTimer;
  String _query = '';
  bool _newestFirst = true;
  bool _loadingAll = false;
  final Map<Json, String> _haystacks = {};

  /// Fields that say when a record happened, best first. The first one a row has is used to put newest records on top.
  static const List<String> _timeKeys = [
    'createdAt',
    'created_at',
    'requestedAt',
    'submittedAt',
    'timestamp',
    'occurredAt',
    'scheduledAt',
    'date',
    'updatedAt',
    'lastUpdated',
    'time',
  ];

  /// Most records pulled in from the server while searching.
  static const int _searchCap = 2000;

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
    _searchTimer?.cancel();
    for (final timer in _filterTimers.values) {
      timer.cancel();
    }
    _search.dispose();
    for (final controller in _filterControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _haystack(Json row) {
    return _haystacks.putIfAbsent(row, () {
      final buffer = StringBuffer();
      void walk(dynamic value, int depth) {
        if (value == null || depth > 3) return;
        if (value is Map) {
          for (final entry in value.entries) {
            buffer
              ..write(entry.key)
              ..write(' ');
            walk(entry.value, depth + 1);
          }
        } else if (value is Iterable) {
          for (final item in value) {
            walk(item, depth + 1);
          }
        } else {
          buffer
            ..write(value)
            ..write(' ');
        }
      }

      walk(row, 0);
      buffer
        ..write(widget.record.title(row))
        ..write(' ')
        ..write(widget.record.subtitle?.call(row) ?? '');
      for (final field in widget.record.fields) {
        buffer
          ..write(' ')
          ..write(field.read(row));
      }
      return buffer.toString().toLowerCase();
    });
  }

  num? _timeOf(Json row) {
    for (final key in _timeKeys) {
      final value = row[key];
      if (value == null) continue;
      if (value is num) return value;
      final parsed = DateTime.tryParse(value.toString());
      if (parsed != null) return parsed.millisecondsSinceEpoch;
      if (value is List && value.length >= 3 && value.every((e) => e is num)) {
        final parts = value.cast<num>();
        return DateTime(
          parts[0].toInt(),
          parts[1].toInt(),
          parts[2].toInt(),
          parts.length > 3 ? parts[3].toInt() : 0,
          parts.length > 4 ? parts[4].toInt() : 0,
          parts.length > 5 ? parts[5].toInt() : 0,
        ).millisecondsSinceEpoch;
      }
    }
    return null;
  }

  /// The records on screen: searched, then ordered newest first (or oldest first when the person flips the order).
  List<Json> get _visible {
    var rows = List<Json>.of(_rows);
    final needles = _query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (needles.isNotEmpty) {
      rows = rows.where((row) {
        final text = _haystack(row);
        return needles.every(text.contains);
      }).toList();
    }
    final stamped = rows.where((row) => _timeOf(row) != null).length;
    if (stamped > 0 && stamped >= rows.length / 2) {
      final decorated = [
        for (var i = 0; i < rows.length; i++) (rows[i], _timeOf(rows[i]), i),
      ];
      decorated.sort((a, b) {
        final ta = a.$2;
        final tb = b.$2;
        if (ta == null && tb == null) return a.$3.compareTo(b.$3);
        if (ta == null) return 1;
        if (tb == null) return -1;
        final c = _newestFirst ? tb.compareTo(ta) : ta.compareTo(tb);
        return c != 0 ? c : a.$3.compareTo(b.$3);
      });
      rows = [for (final d in decorated) d.$1];
    } else if (!_newestFirst) {
      rows = rows.reversed.toList();
    }
    return rows;
  }

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _query = value.trim());
      if (_query.isNotEmpty) _loadRest();
    });
  }

  /// While someone is searching, pull in the rest of the pages so the search covers every record, up to a cap.
  Future<void> _loadRest() async {
    if (_loadingAll) return;
    _loadingAll = true;
    try {
      while (mounted && _query.isNotEmpty && _more && _rows.length < _searchCap) {
        await _loadMore(quiet: true);
      }
    } finally {
      _loadingAll = false;
    }
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final body = await _fetch(0);
      final items = await _enriched(extractItems(body));
      if (!mounted) return;
      setState(() {
        _haystacks.clear();
        _rows
          ..clear()
          ..addAll(items);
        _page = 0;
        _more = widget.paged &&
            hasMorePages(body, 0, widget.pageSize, items.length);
        _loading = false;
      });
      if (_query.isNotEmpty) unawaited(_loadRest());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = failureMessage(e);
      });
    }
  }

  Future<void> _loadMore({bool quiet = false}) async {
    if (_loadingMore) {
      if (quiet) await Future<void>.delayed(const Duration(milliseconds: 120));
      return;
    }
    if (!_more) return;
    setState(() => _loadingMore = true);
    try {
      final next = _page + 1;
      final body = await _fetch(next);
      final items = await _enriched(extractItems(body));
      if (!mounted) return;
      setState(() {
        _rows.addAll(items);
        _page = next;
        _more = hasMorePages(body, next, widget.pageSize, items.length);
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        if (quiet) _more = false;
      });
      if (!quiet) Helpers.showToast(failureMessage(e), isError: true);
    }
  }

  /// The rows with whatever [ResourceListView.enrich] adds. If adding fails the rows are shown as they came.
  Future<List<Json>> _enriched(List<Json> items) async {
    final enrich = widget.enrich;
    if (enrich == null || items.isEmpty) return items;
    try {
      return await enrich(ref, items);
    } catch (_) {
      return items;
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

  ExportTable _exportTable(List<Json> rows) {
    final spec = widget.record;
    final fields = <ExportField>[
      ExportField('Record', (row) => spec.title(row)),
      if (spec.subtitle != null) ExportField('Details', (row) => spec.subtitle!(row)),
      for (final key in spec.badgeKeys) ExportField(humanKey(key), (row) => row[key]),
      for (final field in spec.fields) ExportField(field.label, (row) => field.read(row)),
    ];
    final used = fields.map((f) => f.label).toSet();
    for (final key in _timeKeys) {
      if (rows.any((row) => row[key] != null) && !used.contains(humanKey(key))) {
        fields.add(ExportField(humanKey(key), (row) => displayValue(row[key])));
        break;
      }
    }
    return exportTableFromMaps(
      title: widget.title,
      subtitle: _query.isEmpty ? widget.subtitle : 'Search: $_query',
      rows: rows,
      fields: fields,
      fileStem: widget.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'),
    );
  }

  Future<void> _onCardTap(Json row) async {
    final spec = widget.record;
    final open = spec.onOpen;
    if (spec.openOnTap && open != null) {
      open(context, row);
      return;
    }
    await _openDetails(row);
  }

  Future<void> _openDetails(Json row) async {
    final spec = widget.record;
    final visibleActions = widget.actions
        .where((a) => a.visible == null || a.visible!(row))
        .toList(growable: false);
    final highlights = <DetailLine>[];
    final lines = <DetailLine>[];
    final seen = <String>{};
    for (final field in spec.fields) {
      final value = field.read(row).trim();
      if (value.isEmpty) continue;
      seen.add(value);
      final uid = field.userKey == null ? null : (row[field.userKey!] ?? '').toString();
      if (uid != null && uid.isNotEmpty) {
        lines.add(DetailLine(field.label, value, userId: uid));
      } else if (highlights.length < 3 && value.length <= 18) {
        highlights.add(DetailLine(field.label, value));
      } else {
        lines.add(DetailLine(field.label, value));
      }
    }
    final covered = <String>{
      for (final field in spec.fields)
        if (field.userKey != null) field.userKey!,
    };
    for (final line in detailLinesFor(row, skip: covered)) {
      if (seen.contains(line.value)) continue;
      seen.add(line.value);
      lines.add(line);
    }
    final context = this.context;
    final chosen = ValueNotifier<RowAction?>(null);
    await showDetailsDialog(
      context,
      title: spec.title(row),
      subtitle: spec.subtitle?.call(row),
      icon: spec.icon,
      badges: [
        for (final key in spec.badgeKeys)
          if ((row[key] ?? '').toString().isNotEmpty)
            StatusBadge(status: row[key].toString(), label: spec.badgeLabel?.call(key, row)),
      ],
      highlights: highlights,
      extra: spec.notice?.call(context, row, true),
      lines: lines,
      actions: [
        for (final action in visibleActions)
          OutlinedButton.icon(
            onPressed: () {
              chosen.value = action;
              Navigator.of(context, rootNavigator: true).pop();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: action.danger ? context.palette.danger : context.palette.primary,
            ),
            icon: Icon(action.icon, size: 18),
            label: Text(action.labelOf(row)),
          ),
        if (spec.onOpen != null)
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context, rootNavigator: true).pop();
              spec.onOpen!(this.context, row);
            },
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('Open'),
          ),
      ],
    );
    final action = chosen.value;
    chosen.dispose();
    if (action != null && mounted) await _runAction(action, row);
  }

  Widget _toolbar(BuildContext context, int shown) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (widget.searchable)
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search anything in this list',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _search.clear();
                              _searchTimer?.cancel();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              )
            else
              const Spacer(),
            const SizedBox(width: 8),
            IconButton(
              tooltip: _newestFirst ? 'Newest first. Tap for oldest first' : 'Oldest first. Tap for newest first',
              onPressed: () => setState(() => _newestFirst = !_newestFirst),
              icon: Icon(
                _newestFirst ? Icons.south : Icons.north,
                color: p.textStrong,
                size: 20,
              ),
            ),
            if (widget.exportable)
              ExportButton(
                compact: true,
                tableBuilder: () => _exportTable(_visible),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Text(
                _query.isEmpty
                    ? '$shown ${shown == 1 ? 'record' : 'records'}${_more ? ' loaded' : ''}'
                    : '$shown found for "$_query"${_more ? ', still searching' : ''}',
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
              if (_loadingAll || _loadingMore)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2, color: p.primary),
                  ),
                ),
              const Spacer(),
              Text(
                _newestFirst ? 'Newest first' : 'Oldest first',
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rows = _visible;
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
          if (widget.searchable || widget.exportable) ...[
            const SizedBox(height: 12),
            _toolbar(context, rows.length),
          ],
          const SizedBox(height: 12),
          if (_loading && _rows.isEmpty)
            const LoadingPane()
          else if (_error != null && _rows.isEmpty)
            ErrorPane(message: _error!, onRetry: reload)
          else if (_rows.isEmpty)
            EmptyPane(title: widget.emptyTitle, message: widget.emptyMessage)
          else if (rows.isEmpty && !_more)
            EmptyPane(
              title: 'No match',
              message: 'Nothing in this list matches "$_query".',
            )
          else ...[
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Reveal(
                  delay: Duration(milliseconds: (i % 8) * 40),
                  child: _RecordCard(
                    key: ObjectKey(rows[i]),
                    row: rows[i],
                    spec: widget.record,
                    actions: widget.actions,
                    onAction: _runAction,
                    onDetails: _onCardTap,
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

  /// A short list of choices is a dropdown. A long one opens a search box, so nobody has to scroll to find a value.
  Widget _filterDropdown(FilterSpec filter) {
    if (filter.options.length > 8) {
      return PickerField<String>(
        label: filter.label,
        value: _filterValues[filter.name] ?? '',
        items: [
          const PickerItem<String>(value: '', title: 'Any'),
          for (final option in filter.options) PickerItem<String>(value: option.value, title: option.label),
        ],
        onChanged: (value) {
          setState(() => _filterValues[filter.name] = value);
          reload();
        },
      );
    }
    return DropdownButtonFormField<String>(
      initialValue: _filterValues[filter.name]!.isEmpty ? '' : _filterValues[filter.name],
      isExpanded: true,
      decoration: InputDecoration(labelText: filter.label),
      items: [
        const DropdownMenuItem(value: '', child: Text('Any')),
        for (final option in filter.options) DropdownMenuItem(value: option.value, child: Text(option.label)),
      ],
      onChanged: (value) {
        _filterValues[filter.name] = value ?? '';
        reload();
      },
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
                ? _filterDropdown(filter)
                : TextField(
                    controller: _filterControllers[filter.name],
                    keyboardType: filter.numeric
                        ? const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          )
                        : TextInputType.text,
                    decoration: InputDecoration(labelText: filter.label),
                    onChanged: (value) {
                      _filterTimers[filter.name]?.cancel();
                      _filterTimers[filter.name] = Timer(const Duration(milliseconds: 500), () {
                        if (!mounted) return;
                        _filterValues[filter.name] = value;
                        reload();
                      });
                    },
                    onSubmitted: (value) {
                      _filterTimers[filter.name]?.cancel();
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
        title: action.labelOf(row),
        fields: action.fields,
      );
      if (answered == null) return;
      values = answered;
    } else if (action.confirm != null) {
      final ok = await confirmDialog(
        context,
        title: action.labelOf(row),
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
      Helpers.showToast(action.successMessage ?? '${action.labelOf(row)} done');
      await reload();
    } catch (e) {
      final handler = action.onFailure;
      if (handler != null && mounted) {
        await handler(context, e);
        if (mounted) await reload();
      } else {
        Helpers.showToast(failureMessage(e), isError: true);
      }
    }
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    super.key,
    required this.row,
    required this.spec,
    required this.actions,
    required this.onAction,
    required this.onDetails,
  });

  final Json row;
  final RecordSpec spec;
  final List<RowAction> actions;
  final Future<void> Function(RowAction action, Json row) onAction;
  final Future<void> Function(Json row) onDetails;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final subtitle = spec.subtitle?.call(row) ?? '';
    final avatarId = spec.avatarUserId?.call(row) ?? '';
    final notice = spec.notice?.call(context, row, false);
    final visibleActions = actions
        .where((a) => a.visible == null || a.visible!(row))
        .toList(growable: false);
    final details = <_CardField>[];
    for (final field in spec.fields) {
      final value = field.read(row);
      if (value.trim().isEmpty) continue;
      final uid = field.userKey == null ? '' : (row[field.userKey!] ?? '').toString();
      details.add(_CardField(field.label, value, uid));
    }

    return Panel(
      padding: const EdgeInsets.all(16),
      onTap: () => onDetails(row),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (avatarId.isNotEmpty)
                _PersonLead(userId: avatarId, name: spec.title(row))
              else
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
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (avatarId.isNotEmpty)
                      _PersonLine(userId: avatarId, fallback: subtitle)
                    else if (subtitle.isNotEmpty)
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
                      StatusBadge(status: row[key].toString(), label: spec.badgeLabel?.call(key, row)),
                ],
              ),
              const SizedBox(width: 2),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Icon(Icons.chevron_right, color: p.textMuted, size: 20),
              ),
            ],
          ),
          if (notice != null) ...[
            const SizedBox(height: 12),
            notice,
          ],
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
                          entry.label,
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                        if (entry.userId.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: UserChip(userId: entry.userId, radius: 12),
                          )
                        else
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
                    label: Text(action.labelOf(row)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CardField {
  const _CardField(this.label, this.value, this.userId);
  final String label;
  final String value;
  final String userId;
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
      // A list that is loaded (people to pick from) always opens as a search box, and so does any long list.
      if (field.loader != null || options.length > 8) {
        return PickerField<String>(
          label: field.label,
          helper: field.hint,
          value: options.any((o) => o.value == current) ? current : null,
          items: [
            for (final option in options)
              PickerItem<String>(
                value: option.value,
                title: option.label,
                subtitle: option.subtitle,
                keywords: option.keywords,
                leading: option.personId == null
                    ? null
                    : _ChoiceAvatar(personId: option.personId!, name: option.label, photo: option.photo),
              ),
          ],
          onChanged: (value) => setState(() => _choices[field.name] = value),
        );
      }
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

/// The round picture beside a person in a choice list. It uses the picture the list came with, or looks the person up.
class _ChoiceAvatar extends ConsumerWidget {
  const _ChoiceAvatar({required this.personId, required this.name, this.photo});

  final String personId;
  final String name;
  final String? photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final known = photo != null && photo!.isNotEmpty;
    final card = known ? null : ref.watch(personCardProvider(personId)).value;
    return PersonAvatar(name: name, photo: known ? photo : card?.photo, radius: 18);
  }
}


/// The picture of the person a record is about, in place of its icon. It is looked up by id and kept, so a list of fifty
/// people asks for each of them once.
class _PersonLead extends ConsumerWidget {
  const _PersonLead({required this.userId, required this.name});

  final String userId;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = ref.watch(personCardProvider(userId)).value;
    return PersonAvatar(name: card?.name ?? name, photo: card?.photo, radius: 22);
  }
}

/// Under a person's name: the record's own second line when it has one, then their username and email from their profile.
class _PersonLine extends ConsumerWidget {
  const _PersonLine({required this.userId, required this.fallback});

  final String userId;
  final String fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final card = ref.watch(personCardProvider(userId)).value;
    final profile = card == null
        ? ''
        : [
            if (card.username.isNotEmpty) '@${card.username}',
            if (card.email.isNotEmpty) card.email,
          ].join('  ·  ');
    final lines = <String>[
      if (fallback.isNotEmpty) fallback,
      if (profile.isNotEmpty && profile != fallback) profile,
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines) Text(line, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
        ],
      ),
    );
  }
}
