import 'package:material_ui/material_ui.dart';

import 'design_system_showcase.dart';

/// Independent entry point for previewing the NIYATA Design System:
/// `flutter run -t lib/design_system/showcase/main.dart`
void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: DesignSystemShowcase(),
    ),
  );
}
