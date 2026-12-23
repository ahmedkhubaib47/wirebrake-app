import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/services/engine_service.dart';
import 'core/services/safety_lists.dart';
import 'core/storage/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  // Loads ML weights if present; falls back to rules-only if not.
  final engine = await loadEngine();
  final builtInLists = await loadBuiltInLists();
  runApp(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(LocalStore(prefs)),
        builtInListsProvider.overrideWithValue(builtInLists),
        engineProvider.overrideWith(
          (ref) => engine.withPack(ref.watch(safetyPackProvider)),
        ),
      ],
      child: const WireBrakeApp(),
    ),
  );
}
