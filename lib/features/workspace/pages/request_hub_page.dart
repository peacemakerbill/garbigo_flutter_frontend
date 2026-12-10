import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/workspace/pages/client_collector_pages.dart';
import 'package:garbigo_frontend/features/workspace/pages/forms.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart';

/// Asking for a garbage pickup or a septic service, and following the ones already asked for, in one place. On a wide
/// screen the form sits beside the list. On a narrow one a switch at the top flips between them, and a new request jumps
/// straight to the list.
class RequestHubPage extends StatefulWidget {
  const RequestHubPage({super.key, required this.kind});

  final RequestKind kind;

  @override
  State<RequestHubPage> createState() => _RequestHubPageState();
}

class _RequestHubPageState extends State<RequestHubPage> {
  final GlobalKey<ResourceListViewState> _list = GlobalKey<ResourceListViewState>();

  /// 0 is the form, 1 is the list. Only used on a narrow screen.
  int _view = 0;

  /// Changes after each request, which gives the form a clean start.
  int _formVersion = 0;

  void _created() {
    setState(() {
      _view = 1;
      _formVersion++;
    });
    // The list is already built, so it is told to fetch the new request.
    _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kind = widget.kind;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 1000;
        final form = NewRequestPage(
          key: ValueKey('new-${kind.path}-$_formVersion'),
          kind: kind,
          onCreated: _created,
        );
        final mine = MyRequestsPage(kind: kind, listKey: _list);
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 480, child: form),
              VerticalDivider(width: 1, thickness: 1, color: p.outline),
              Expanded(child: mine),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _ViewPills(
                  labels: ['New request', 'My ${kind.plural.toLowerCase()}'],
                  icons: [Icons.add_circle_outline, kind.icon],
                  selected: _view,
                  onChanged: (i) => setState(() => _view = i),
                ),
              ),
            ),
            // Both stay built, so a half written request is still there after a look at the list.
            Expanded(child: IndexedStack(index: _view, children: [form, mine])),
          ],
        );
      },
    );
  }
}

/// Two rounded switches, the same shape as the tabs.
class _ViewPills extends StatelessWidget {
  const _ViewPills({required this.labels, required this.icons, required this.selected, required this.onChanged});

  final List<String> labels;
  final List<IconData> icons;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < labels.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onChanged(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: i == selected ? p.primary : p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: i == selected ? p.primary : p.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icons[i], size: 16, color: i == selected ? p.onPrimary : p.textMuted),
                  const SizedBox(width: 7),
                  Text(
                    labels[i],
                    style: TextStyle(
                      color: i == selected ? p.onPrimary : p.textStrong,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
