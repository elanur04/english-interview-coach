import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/chat_message.dart';
import '../models/content.dart';
import '../services/tutor.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/correction_box.dart';
import '../widgets/stickers.dart';

/// Sohbet bitince: iyi yapılanlar, en önemli hatalar, öğrenilecek kelimeler.
class ChatSummaryScreen extends StatefulWidget {
  const ChatSummaryScreen({
    super.key,
    required this.scenario,
    required this.history,
  });

  final Scenario scenario;
  final List<ChatMessage> history;

  @override
  State<ChatSummaryScreen> createState() => _ChatSummaryScreenState();
}

class _ChatSummaryScreenState extends State<ChatSummaryScreen> {
  ChatSummary? _summary;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final scope = AppScope.read(context);
    setState(() => _error = null);
    try {
      final summary = await scope.tutor.summarize(
        scenario: widget.scenario,
        learner: scope.notifier!.learner,
        history: widget.history,
      );
      if (mounted) setState(() => _summary = summary);
    } on TutorException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Özet hazırlanamadı. Tekrar dene.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return StarScaffold(
      appBar: AppBar(title: const Text('Sohbet özeti')),
      body: PageWidth(
        child: _error != null
            ? EmptyState(
                title: 'Özet hazırlanamadı',
                body: _error!,
                action: FilledButton(
                  onPressed: _load,
                  child: const Text('Tekrar dene'),
                ),
              )
            : summary == null
            ? const EmptyState(
                title: 'Özet hazırlanıyor...',
                body: 'Konuşman gözden geçiriliyor.',
              )
            : _content(context, summary),
      ),
      bottomNavigationBar: BottomBar(
        child: FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Bitir'),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ChatSummary s) {
    final app = context.app;
    final unsaved = s.words.where((w) => !app.isSaved(w.en)).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        if (s.strengths.isNotEmpty) ...[
          Text('İyi yaptıkların', style: context.text.titleLarge),
          const SizedBox(height: 6),
          for (final t in s.strengths)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(t, style: context.text.bodyLarge),
            ),
          const SizedBox(height: 20),
        ],
        Text('Düzeltilecekler', style: context.text.titleLarge),
        const SizedBox(height: 8),
        if (s.mistakes.isEmpty)
          Text(
            'Önemli bir hata bulunmadı.',
            style: context.text.bodyLarge?.copyWith(
              color: context.colors.muted,
            ),
          )
        else
          CorrectionBox(corrections: s.mistakes, showOriginal: true),
        const SizedBox(height: 26),
        if (s.words.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bu sohbetten kelimeler',
                  style: context.text.titleLarge,
                ),
              ),
              if (unsaved.isNotEmpty)
                TextButton(
                  onPressed: () => unsaved.forEach(app.saveWord),
                  child: const Text('Hepsini ekle'),
                ),
            ],
          ),
          for (final w in s.words) SaveableWordRow(word: w),
        ],
      ],
    );
  }
}
