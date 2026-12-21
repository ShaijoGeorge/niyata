import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'strokes.dart';

/// Calibrated matte surface decorations with 1px hairlines and zero blurs/shadows.
class NiyataSurfaces {
  NiyataSurfaces._();

  static BoxDecoration surface1(
    NiyataColors colors, {
    BorderRadius? borderRadius,
    bool strongBorder = false,
  }) {
    return BoxDecoration(
      color: colors.bgSurface1,
      borderRadius: borderRadius,
      border: Border.fromBorderSide(
        strongBorder
            ? NiyataStrokes.strongSide(colors)
            : NiyataStrokes.subtleSide(colors),
      ),
    );
  }

  static BoxDecoration surface2(
    NiyataColors colors, {
    BorderRadius? borderRadius,
    bool strongBorder = false,
  }) {
    return BoxDecoration(
      color: colors.bgSurface2,
      borderRadius: borderRadius,
      border: Border.fromBorderSide(
        strongBorder
            ? NiyataStrokes.strongSide(colors)
            : NiyataStrokes.subtleSide(colors),
      ),
    );
  }

  static BoxDecoration surface3(
    NiyataColors colors, {
    BorderRadius? borderRadius,
  }) {
    return BoxDecoration(
      color: colors.bgSurface3,
      borderRadius: borderRadius,
      border: NiyataStrokes.subtle(colors),
    );
  }

  static BoxDecoration inverted(
    NiyataColors colors, {
    BorderRadius? borderRadius,
  }) {
    return BoxDecoration(
      color: colors.accentSolid,
      borderRadius: borderRadius,
    );
  }
}
