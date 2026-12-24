import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_dispatch_mobile/app/app.dart';
import 'package:smart_dispatch_mobile/core/config/server_url_override.dart';
import 'package:smart_dispatch_mobile/core/error/retry_policy.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final prefs = await SharedPreferences.getInstance();
  seedServerUrlOverride(prefs.getString(serverUrlOverrideStorageKey));
  runApp(const ProviderScope(retry: retryPolicy, child: MainApp()));
}
