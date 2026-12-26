import 'package:material_ui/material_ui.dart';

import 'logic/app_state.dart';
import 'services/gemini_tutor.dart';
import 'services/hearing.dart';
import 'services/practice_tutor.dart';
import 'services/speech.dart';
import 'services/tutor.dart';

/// Uygulama durumunu ve servisleri widget ağacına taşır.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState state,
    required this.speech,
    required this.hearing,
    this.tutorOverride,
    required super.child,
  }) : super(notifier: state);

  final Speech speech;
  final Hearing hearing;

  /// Verilirse ayarlardaki API anahtarı yerine bu motor kullanılır.
  final Tutor? tutorOverride;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  /// Yeniden çizim bağı kurmadan okur; olay işleyicilerinde kullanılır.
  static AppScope read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!;

  Tutor get tutor {
    if (tutorOverride case final t?) return t;
    final state = notifier!;
    return state.apiKey.isEmpty
        ? PracticeTutor(state.content)
        : GeminiTutor(apiKey: state.apiKey, model: state.model);
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      super.updateShouldNotify(oldWidget) ||
      tutorOverride != oldWidget.tutorOverride;
}

extension AppScopeX on BuildContext {
  /// Durumu dinler: değişince widget yeniden çizilir.
  AppState get app => AppScope.of(this).notifier!;

  /// Durumu dinlemeden okur.
  AppState get appRead => AppScope.read(this).notifier!;

  Speech get speech => AppScope.read(this).speech;
  Hearing get hearing => AppScope.read(this).hearing;
}
