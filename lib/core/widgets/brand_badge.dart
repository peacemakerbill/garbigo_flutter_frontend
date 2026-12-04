import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';

/// The Garbigo logo, sized for the top right corner of a bar. Every top bar and app bar carries one, so the brand is in
/// the same place on desktop, web, Android and iOS.
///
/// On a bar painted in the theme's accent colour, set [inverse] so the tile and bin swap colours and stay visible.
class BrandBadge extends StatelessWidget {
  const BrandBadge({super.key, this.size = 34, this.inverse = false, this.padded = false});

  /// A badge with the right margin an [AppBar] action needs.
  const BrandBadge.appBar({super.key, this.size = 30, this.inverse = false}) : padded = true;

  final double size;
  final bool inverse;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mark = inverse
        ? GarbigoMark(size: size, tile: p.surface, glyph: p.primary, leaf: p.surface)
        : GarbigoMark(size: size);
    return Padding(
      padding: EdgeInsets.only(left: 4, right: padded ? 14 : 0),
      child: Semantics(
        label: 'Garbigo',
        image: true,
        child: Tooltip(message: 'Garbigo', child: ExcludeSemantics(child: mark)),
      ),
    );
  }
}
