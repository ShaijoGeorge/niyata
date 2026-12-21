import 'package:material_ui/material_ui.dart';

import 'colors.dart';

/// Border widths and reusable monochrome border definitions.
class NiyataBorders {
  NiyataBorders._();

  static const double hairline = 1.0;
  static const double focused = 1.5;

  static const BorderSide subtleSide = BorderSide(
    color: NiyataColors.borderSubtle,
    width: hairline,
  );

  static const BorderSide elevatedSide = BorderSide(
    color: NiyataColors.borderElevated,
    width: hairline,
  );

  static const BorderSide highlightSide = BorderSide(
    color: NiyataColors.borderHighlight,
    width: hairline,
  );

  static const BorderSide focusSide = BorderSide(
    color: NiyataColors.borderFocus,
    width: focused,
  );

  static const BorderSide errorSide = BorderSide(
    color: NiyataColors.error,
    width: hairline,
  );

  static final Border subtle = Border.fromBorderSide(subtleSide);
  static final Border elevated = Border.fromBorderSide(elevatedSide);
  static final Border highlight = Border.fromBorderSide(highlightSide);
}
