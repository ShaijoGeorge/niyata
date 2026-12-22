import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'services/date_formatter.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enforce full screen immersive mode
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await DateFormatter.initializeAllLocales();

  // Initialize Supabase safely; failures or missing config never block the clock.
  await SupabaseService.initialize();

  runApp(const NiyataApp());
}
