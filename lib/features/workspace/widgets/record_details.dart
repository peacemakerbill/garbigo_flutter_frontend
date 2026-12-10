import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:flutter/services.dart';

/// "createdAt" becomes "Created at", "mpesa_phone" becomes "Mpesa phone".
String humanKey(String key) {
  final spaced = key
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .trim();
  if (spaced.isEmpty) return key;
  return '${spaced[0].toUpperCase()}${spaced.substring(1).toLowerCase()}';
}

/// One line of a details window.
class DetailLine {
  const DetailLine(this.label, this.value, {this.userId});

  final String label;
  final String value;

  /// When set, the value is a person and is drawn as their picture and name.
  final String? userId;
}

/// Every readable value in a record, for the "all details" part of a details window. Empty values and long nested lists are
/// left out.
/// Keys that hold a person's id. Their lines are drawn as a picture and name that open the person's card.
const personKeys = <String>{
  'userId', 'clientId', 'collectorId', 'reviewerId', 'applicantId', 'assignedTo', 'assignedToId', 'assignedStaffId',
  'senderId', 'recipientId', 'ownerId', 'staffId', 'createdBy', 'approvedBy', 'verifiedBy', 'reviewedBy', 'decidedBy',
  'customerId', 'raterId', 'ratedUserId', 'authorId', 'actorId',
};

List<DetailLine> detailLinesFor(Json row, {Set<String> skip = const {}}) {
  final out = <DetailLine>[];
  row.forEach((key, value) {
    if (skip.contains(key)) return;
    if (value == null) return;
    // Profile details added for searching (`collectorIdDetails` and the like) are not a record's own values.
    if (key.endsWith('Details') && value is Map) return;
    final text = displayValue(value).trim();
    if (text.isEmpty || text == '[]' || text == '{}') return;
    if (text.length > 600) return;
    final isPerson = personKeys.contains(key) && value is String && value.length >= 12;
    out.add(DetailLine(humanKey(key), text, userId: isPerson ? value : null));
  });
  return out;
}

/// A window that shows a record in full. [lead] is the short summary at the top, [highlights] the figures worth reading
/// first, and [lines] everything else. [actions] are buttons along the bottom.
Future<void> showDetailsDialog(
  BuildContext context, {
  required String title,
  String? subtitle,
  IconData icon = Icons.receipt_long_outlined,
  List<Widget> badges = const [],
  List<DetailLine> highlights = const [],
  List<DetailLine> lines = const [],
  List<Widget> actions = const [],
  Widget? extra,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final p = context.palette;
      return Dialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p.radius + 4)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 8, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(p.radius * 0.8)),
                      child: Icon(icon, color: p.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: p.textStrong,
                              fontFamily: p.displayFont,
                              fontWeight: FontWeight.w700,
                              fontSize: 20,
                              height: 1.2,
                            ),
                          ),
                          if (subtitle != null && subtitle.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(subtitle, style: TextStyle(color: p.textMuted, fontSize: 13)),
                            ),
                          if (badges.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Wrap(spacing: 6, runSpacing: 6, children: badges),
                            ),
                        ],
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
                child: _DetailsScroll(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (highlights.isNotEmpty)
                        Wrap(
                          spacing: 24,
                          runSpacing: 14,
                          children: [
                            for (final h in highlights)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    h.label.toUpperCase(),
                                    style: TextStyle(color: p.textMuted, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    h.value,
                                    style: TextStyle(
                                      color: p.textStrong,
                                      fontFamily: p.displayFont,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      if (extra != null) ...[
                        const SizedBox(height: 16),
                        extra,
                      ],
                      if (lines.isNotEmpty) ...[
                        if (highlights.isNotEmpty || extra != null) const SizedBox(height: 18),
                        for (var i = 0; i < lines.length; i++)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              border: Border(top: BorderSide(color: i == 0 ? Colors.transparent : p.outline)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 150,
                                  child: Text(lines[i].label, style: TextStyle(color: p.textMuted, fontSize: 13)),
                                ),
                                Expanded(
                                  child: (lines[i].userId ?? '').isNotEmpty
                                      ? Align(
                                          alignment: Alignment.centerLeft,
                                          child: UserChip(userId: lines[i].userId!, radius: 13),
                                        )
                                      : Text(
                                          lines[i].value,
                                          style: TextStyle(color: p.textStrong, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.35),
                                        ),
                                ),
                                InkResponse(
                                  onTap: () async {
                                    await Clipboard.setData(ClipboardData(text: lines[i].value));
                                    Toaster.info('${lines[i].label} copied.');
                                  },
                                  radius: 16,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 8, top: 1),
                                    child: Icon(Icons.copy_outlined, size: 15, color: p.textMuted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              if (actions.isNotEmpty) ...[
                Divider(height: 1, color: p.outline),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: actions),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

/// The scrolling part of a details window. The scroll bar is always drawn, so it is clear there is more below when the
/// window is shorter than the record.
class _DetailsScroll extends StatefulWidget {
  const _DetailsScroll({required this.child});

  final Widget child;

  @override
  State<_DetailsScroll> createState() => _DetailsScrollState();
}

class _DetailsScrollState extends State<_DetailsScroll> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _controller,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: widget.child,
      ),
    );
  }
}

/// Opens [page] as its own screen with a back arrow, for the list behind a card.
Future<void> openPageWithTitle(BuildContext context, String title, Widget page) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (context) {
        final p = context.palette;
        return Scaffold(
          backgroundColor: p.background,
          appBar: AppBar(
            backgroundColor: p.surface,
            foregroundColor: p.textStrong,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: Text(title, style: TextStyle(fontFamily: p.displayFont, fontWeight: FontWeight.w700)),
          ),
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1100), child: page),
          ),
        );
      },
    ),
  );
}
