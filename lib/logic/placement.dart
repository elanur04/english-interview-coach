import '../models/content.dart';

/// Yerleştirme testini değerlendirir. Kullanıcı, iki sorusunu birden doğru
/// yaptığı ardışık seviyelerin bir üstünden başlar.
String placeUser(List<PlacementQuestion> questions, List<bool> results) {
  final order = <String>[];
  final mistakes = <String, int>{};
  for (var i = 0; i < questions.length; i++) {
    final level = questions[i].level;
    if (!order.contains(level)) order.add(level);
    final correct = i < results.length && results[i];
    if (!correct) mistakes[level] = (mistakes[level] ?? 0) + 1;
  }
  for (final level in order) {
    if ((mistakes[level] ?? 0) > 0) return level;
  }
  return order.last;
}
