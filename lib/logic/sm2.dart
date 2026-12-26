import '../models/saved_word.dart';

/// Kart çevrildikten sonraki dört cevap ve SM-2 puanları.
enum Rating {
  forgot(1, 'Bilmedim'),
  hard(3, 'Zor'),
  good(4, 'İyi'),
  easy(5, 'Kolay');

  const Rating(this.value, this.label);
  final int value;
  final String label;
}

/// SM-2 aralıklı tekrar algoritması. Arayüzden ve depodan bağımsızdır.
///
/// Bilinmeyen kelime ertesi güne döner. Bilinen kelime 1 gün, 6 gün, sonra
/// önceki aralık x kolaylık katsayısı kadar sonra yeniden sorulur.
SavedWord reviewSm2(SavedWord word, Rating rating, DateTime now) {
  final q = rating.value;
  var ease = word.ease;
  var repetitions = 0;
  var interval = 1;

  if (q >= 3) {
    ease += 0.1 - (5 - q) * (0.08 + (5 - q) * 0.02);
    ease = double.parse(ease.toStringAsFixed(2)); // kayan nokta artığını siler
    if (ease < 1.3) ease = 1.3;
    repetitions = word.repetitions + 1;
    interval = switch (repetitions) {
      1 => 1,
      2 => 6,
      _ => (word.interval * ease).round(),
    };
  }

  return word.reviewed(
    ease: ease,
    repetitions: repetitions,
    interval: interval,
    // Saat değil gün önemli: kelime o günün başından itibaren sorulabilir.
    dueAt: DateTime(now.year, now.month, now.day + interval),
  );
}
