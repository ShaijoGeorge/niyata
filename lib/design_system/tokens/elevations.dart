import 'package:material_ui/material_ui.dart';

/// Restrained monochrome elevation shadows without neon or bright glows.
class NiyataElevations {
  NiyataElevations._();

  static const List<BoxShadow> none = [];

  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x52000000), blurRadius: 18, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(color: Color(0x8A000000), blurRadius: 28, offset: Offset(0, 12)),
  ];

  static const List<BoxShadow> modal = [
    BoxShadow(color: Color(0xA6000000), blurRadius: 36, offset: Offset(0, 16)),
  ];
}
