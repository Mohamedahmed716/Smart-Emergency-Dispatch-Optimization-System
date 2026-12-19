import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/app.dart';
import 'package:smart_dispatch_mobile/core/error/retry_policy.dart';

void main() {
  runApp(const ProviderScope(retry: retryPolicy, child: MainApp()));
}
