import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/content_repository.dart';
import 'data/storage.dart';
import 'logic/app_state.dart';
import 'services/hearing.dart';
import 'services/speech.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final content = await ContentRepository.load(rootBundle);
  final state = AppState(content: content, storage: PreferencesStorage());
  await state.load();
  runApp(
    ParlaApp(state: state, speech: DeviceSpeech(), hearing: DeviceHearing()),
  );
}
