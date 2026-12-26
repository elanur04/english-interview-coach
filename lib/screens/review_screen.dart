import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/sm2.dart';
import '../models/saved_word.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/marker_paint.dart';
import '../widgets/stickers.dart';

void openReview(BuildContext context, List<SavedWord> words) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ReviewScreen(words: words),
    ),
  );
}

/// Kelime kartları. "Bilmedim" denen kart turun sonunda bir kez daha gelir.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.words});
  final List<SavedWord> words;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final List<SavedWord> _queue = [...widget.words];
  final Stopwatch _watch = Stopwatch()..start();
  int _forgotten = 0;
  int _index = 0;
  bool _revealed = false;

  bool get _done => _index >= _queue.length;

  /// Kuyruğun sonuna eklenen kartlar ikinci denemedir.
  bool get _isRepeat => _index >= widget.words.length;

  void _reveal() {
    setState(() => _revealed = true);
    speakOrExplain(context, _queue[_index].en);
  }

  void _answer(Rating rating) {
    final word = _queue[_index];
    // Takvimi ilk cevap belirler. Turun sonundaki ikinci deneme alıştırmadır.
    context.speech.stop().ignore();
    if (!_isRepeat) {
      context.appRead.reviewWord(
        word,
        rating,
        responseMs: _watch.elapsedMilliseconds,
      );
      if (rating == Rating.forgot) _forgotten++;
    }
    if (rating == Rating.forgot) _queue.add(word);
    setState(() {
      _index++;
      _revealed = false;
    });
    _watch.reset();
    if (_done) {
      context.appRead.addXp(5 + widget.words.length.clamp(0, 15));
      celebrate(context, big: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Marker.of(context.app.levelId);
    return StarScaffold(
      quiz: true,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kapat',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 20),
          child: MarkerProgress(value: _index / _queue.length, color: color),
        ),
      ),
      body: _done ? _summary() : _card(context, color),
      bottomNavigationBar: BottomBar(child: _actions(context)),
    );
  }

  Widget _card(BuildContext context, Color color) {
    final word = _queue[_index].word;
    final dark = context.text.bodyLarge?.copyWith(color: ink);
    return PageWidth(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Semantics(
          button: !_revealed,
          child: GestureDetector(
            onTap: _revealed ? null : _reveal,
            child: Foil(
              colors: Marker.cardOf(context.app.levelId),
              radius: 28,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 340),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BigWord(word.en),
                    Phonetic(word.en, color: ink, size: 20),
                    Transform.translate(
                      offset: const Offset(-12, 0),
                      child: ListenButton(text: word.en, color: ink, size: 28),
                    ),
                    if (word.example.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(word.example, style: dark),
                    ],
                    const SizedBox(height: 20),
                    if (_revealed) ...[
                      Text(
                        word.tr,
                        style: context.text.headlineMedium?.copyWith(
                          color: ink,
                        ),
                      ),
                      if (word.definition.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(word.definition, style: dark),
                      ],
                      if (word.exampleTr.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          word.exampleTr,
                          style: context.text.bodyMedium?.copyWith(color: ink),
                        ),
                      ],
                    ] else
                      Text(
                        'Anlamını aklından söyle, sonra karta dokun.',
                        style: context.text.bodyMedium?.copyWith(color: ink),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actions(BuildContext context) {
    if (_done) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Bitir'),
        ),
      );
    }
    if (!_revealed) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _reveal,
          child: const Text('Anlamını göster'),
        ),
      );
    }
    return Row(
      children: [
        for (final r in Rating.values) ...[
          if (r.index > 0) const SizedBox(width: 8),
          Expanded(child: _ratingButton(context, r)),
        ],
      ],
    );
  }

  Widget _ratingButton(BuildContext context, Rating rating) {
    final c = context.colors;
    final next = reviewSm2(_queue[_index], rating, context.appRead.now);
    final forgot = rating == Rating.forgot;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        backgroundColor: forgot ? c.wrongPanel : null,
        side: BorderSide(color: forgot ? c.wrongPanel : c.line, width: 1.5),
      ),
      onPressed: () => _answer(rating),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(rating.label, style: context.text.titleSmall),
          ),
          if (!_isRepeat)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                next.interval == 1 ? 'yarın' : '${next.interval} gün',
                style: context.text.labelSmall?.copyWith(
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _summary() {
    final total = widget.words.length;
    return Center(
      child: EmptyState(
        title: '$total kelimenin ${total - _forgotten} tanesini hatırladın',
        body: _forgotten == 0
            ? 'Hepsi zamanı gelince yeniden sorulacak.'
            : 'Hatırlayamadıkların yarın yeniden sorulacak.',
      ),
    );
  }
}
