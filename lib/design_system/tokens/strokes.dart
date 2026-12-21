import 'package:material_ui/material_ui.dart';

import 'colors.dart';

/// 1px hairline and 1.5px focused stroke helpers for NIYATA.
class NiyataStrokes {
  NiyataStrokes._();

  static const double hairline = 1.0;
  static const double focused = 1.5;

  static BorderSide subtleSide(NiyataColors colors) =>
      BorderSide(color: colors.borderSubtle, width: hairline);

  static BorderSide strongSide(NiyataColors colors) =>
      BorderSide(color: colors.borderStrong, width: hairline);

  static BorderSide focusSide(NiyataColors colors) =>
      BorderSide(color: colors.accentSolid, width: focused);

  static Border subtle(NiyataColors colors) =>
      Border.fromBorderSide(subtleSide(colors));

  static Border strong(NiyataColors colors) =>
      Border.fromBorderSide(strongSide(colors));

  static Border focus(NiyataColors colors) =>
      Border.fromBorderSide(focusSide(colors));
}
