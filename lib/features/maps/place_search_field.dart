import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/maps/maps_api.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

/// A search box with address suggestions. Typing waits 300 ms after the last key before asking the server, and every
/// search shares one session so Google bills it once. Picking a suggestion calls [onPicked] with a place that always
/// has coordinates.
class PlaceSearchField extends ConsumerStatefulWidget {
  const PlaceSearchField({
    super.key,
    required this.onPicked,
    this.near,
    this.hint = 'Search for an address or place',
    this.autofocus = false,
  });

  final void Function(PlaceInfo place) onPicked;
  final LatLng? near;
  final String hint;
  final bool autofocus;

  @override
  ConsumerState<PlaceSearchField> createState() => _PlaceSearchFieldState();
}

class _PlaceSearchFieldState extends ConsumerState<PlaceSearchField> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  Timer? _debounce;
  String _session = newPlacesSession();
  List<PlaceHit> _hits = const [];
  bool _loading = false;
  String? _error;
  int _ticket = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 3) {
      setState(() {
        _hits = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    final ticket = ++_ticket;
    try {
      final hits = await ref.read(mapsApiProvider).suggest(q, near: widget.near, session: _session);
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _hits = hits;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _hits = const [];
        _loading = false;
        _error = describeServiceError(e);
      });
    }
  }

  Future<void> _pick(PlaceHit hit) async {
    setState(() => _loading = true);
    try {
      PlaceInfo place;
      if (hit.point != null && hit.placeId.isEmpty) {
        place = PlaceInfo(placeId: '', name: hit.title, address: hit.subtitle, city: '', point: hit.point!);
      } else {
        place = await ref.read(mapsApiProvider).details(hit.placeId, session: _session);
      }
      if (!mounted) return;
      _session = newPlacesSession();
      _text.text = place.name.isNotEmpty ? place.name : hit.title;
      _focus.unfocus();
      setState(() {
        _hits = const [];
        _loading = false;
      });
      widget.onPicked(place);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = describeServiceError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _text,
          focusNode: _focus,
          autofocus: widget.autofocus,
          onChanged: _changed,
          textInputAction: TextInputAction.search,
          style: TextStyle(color: p.textStrong),
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: Icon(Icons.search, color: p.textMuted),
            suffixIcon: _loading
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: p.primary),
                    ),
                  )
                : (_text.text.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(Icons.close, color: p.textMuted),
                        onPressed: () {
                          _text.clear();
                          _changed('');
                        },
                      )),
            filled: true,
            fillColor: p.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(p.radius),
              borderSide: BorderSide(color: p.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(p.radius),
              borderSide: BorderSide(color: p.outline),
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(_error!, style: TextStyle(color: p.danger, fontSize: 13)),
          ),
        if (_hits.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(p.radius),
              border: Border.all(color: p.outline),
            ),
            child: Column(
              children: [
                for (final hit in _hits)
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.place_outlined, color: p.primary),
                    title: Text(hit.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textStrong)),
                    subtitle: hit.subtitle.isEmpty
                        ? null
                        : Text(hit.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted)),
                    onTap: () => _pick(hit),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
