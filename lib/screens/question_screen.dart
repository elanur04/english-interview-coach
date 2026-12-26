import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/interview.dart';
import '../models/content.dart';
import '../services/tutor.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/correction_box.dart';
import '../widgets/foil.dart';
import '../widgets/speak_timer.dart';
import '../widgets/stage.dart';
import '../widgets/tappable_text.dart';
import '../widgets/stickers.dart';

const maxAnswerLength = 1500;

void openQuestion(BuildContext context, InterviewQuestion question) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => QuestionScreen(question: question)),
  );
}

class QuestionListScreen extends StatelessWidget {
  const QuestionListScreen({super.key, required this.category});
  final InterviewCategory category;

  @override
  Widget build(BuildContext context) {
    return StarScaffold(
      appBar: AppBar(title: Text(category.name)),
      body: PageWidth(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          itemCount: category.questions.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (context, i) =>
              QuestionRow(question: category.questions[i], border: false),
        ),
      ),
    );
  }
}

/// Soruyu iki dilde gösteren satır.
class QuestionRow extends StatelessWidget {
  const QuestionRow({super.key, required this.question, this.border = true});
  final InterviewQuestion question;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final answered = StudyLanguage.values.any(
      (l) => app.answerOf(question, l).isNotEmpty,
    );
    final status = app.isReady(question)
        ? 'Hazırsın'
        : answered
        ? 'Cevap yazdın'
        : '';
    return InkWell(
      onTap: () => openQuestion(context, question),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: border
            ? BoxDecoration(
                border: Border(bottom: BorderSide(color: context.colors.line)),
              )
            : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(question.text, style: context.text.titleMedium),
                  Text(question.translation, style: context.text.bodySmall),
                  if (status.isNotEmpty)
                    Text(
                      status,
                      style: context.text.labelSmall?.copyWith(
                        color: context.colors.correct,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

/// Tek bir mülakat sorusu: cevap yaz, değerlendir, örnekle karşılaştır.
class QuestionScreen extends StatefulWidget {
  const QuestionScreen({super.key, required this.question});
  final InterviewQuestion question;

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  late StudyLanguage _language = context.appRead.interviewLanguage;
  late final _answer = TextEditingController(
    text: context.appRead.answerOf(widget.question, _language),
  );
  bool _showSample = false;
  bool _loading = false;
  AnswerCheck? _check;
  AnswerFeedback? _feedback;
  String? _error;

  InterviewQuestion get _q => widget.question;
  String get _sample => _language.isTurkish ? _q.answerTr : _q.answer;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  /// Dil değişince her dilin kendi cevabı gelir.
  void _setLanguage(StudyLanguage language) {
    if (language == _language || _loading) return;
    final app = context.appRead
      ..saveAnswer(_q, _answer.text, _language)
      ..setInterviewLanguage(language);
    setState(() {
      _language = language;
      _answer.text = app.answerOf(_q, language);
      _check = null;
      _feedback = null;
      _error = null;
    });
  }

  Future<void> _evaluate() async {
    final text = _answer.text.trim();
    if (text.isEmpty || _loading) return;
    FocusScope.of(context).unfocus();
    final scope = AppScope.read(context);
    final app = scope.notifier!;
    final firstTime = app.answerOf(_q, _language).isEmpty;
    app.saveAnswer(_q, text, _language);
    if (firstTime) app.addXp(10);
    setState(() {
      _check = AnswerCheck(_q, text, language: _language);
      _feedback = null;
      _error = null;
      _loading = scope.tutor.isLive;
    });
    if (!scope.tutor.isLive) return;
    try {
      final feedback = await scope.tutor.reviewAnswer(
        question: _q,
        answer: text,
        learner: app.learner,
        language: _language,
      );
      if (mounted) setState(() => _feedback = feedback);
    } on TutorException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Değerlendirilemedi. Tekrar dene.');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final ready = app.isReady(_q);
    final muted = context.text.bodyMedium?.copyWith(
      color: context.colors.muted,
    );
    return StarScaffold(
      appBar: AppBar(title: Text(app.content.sectionOf(_q))),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            SegmentedPill<StudyLanguage>(
              value: _language,
              options: {for (final l in StudyLanguage.values) l: l.label},
              onChanged: _setLanguage,
            ),
            const SizedBox(height: 18),
            if (_language.isTurkish)
              Text(_q.translation, style: context.text.headlineLarge)
            else
              TappableText(
                _q.text,
                style: context.text.headlineLarge,
                technical: true,
              ),
            const SizedBox(height: 4),
            Text(_language.isTurkish ? _q.text : _q.translation, style: muted),
            Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-12, 0),
                child: ListenButton(
                  text: _language.isTurkish ? _q.translation : _q.text,
                  language: _language.code,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Cevabında olsun', style: context.text.titleMedium),
            const SizedBox(height: 6),
            for (final (i, p) in _q.points.indexed)
              _PointRow(label: p.label, found: _check?.points[i].found),
            if (_q.phrases.isNotEmpty && !_language.isTurkish) ...[
              const SizedBox(height: 14),
              Text('İşine yarayacak kalıplar', style: context.text.titleMedium),
              const SizedBox(height: 6),
              for (final p in _q.phrases) ...[
                Text(p.en, style: context.text.bodyLarge),
                Text(p.tr, style: context.text.bodySmall),
                const SizedBox(height: 8),
              ],
            ],
            const SizedBox(height: 10),
            const SpeakTimer(),
            const SizedBox(height: 12),
            AnswerField(controller: _answer, language: _language),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: _answer,
              builder: (context, _) => SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _answer.text.trim().isEmpty || _loading
                      ? null
                      : _evaluate,
                  child: Text(
                    _loading ? 'Değerlendiriliyor...' : 'Cevabımı değerlendir',
                  ),
                ),
              ),
            ),
            if (_check case final check?) ...[
              const SizedBox(height: 22),
              ..._result(context, check),
            ],
            const SizedBox(height: 22),
            if (!_showSample)
              TextButton(
                onPressed: () => setState(() => _showSample = true),
                child: const Text('Örnek cevabı göster'),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Text('Örnek cevap', style: context.text.titleLarge),
                  ),
                  ListenButton(text: _sample, language: _language.code),
                ],
              ),
              const SizedBox(height: 4),
              if (_language.isTurkish)
                Text(_sample, style: context.text.bodyLarge)
              else
                TappableText(_sample, technical: true),
              const SizedBox(height: 8),
              Text(
                'Ezberleme. Yapısını al, içini kendi deneyiminle doldur.',
                style: context.text.bodySmall,
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(
        child: ready
            ? OutlinedButton(
                onPressed: () => app.setReady(_q, false),
                child: const Text('Tekrar çalışacağım'),
              )
            : _check == null && !_showSample
            // Önce cevap denensin diye ana düğme "değerlendir" olarak kalır.
            ? OutlinedButton(
                onPressed: _markReady,
                child: const Text('Bu soruya hazırım'),
              )
            : FilledButton(
                onPressed: _markReady,
                child: const Text('Bu soruya hazırım'),
              ),
      ),
    );
  }

  void _markReady() {
    context.appRead.setReady(_q, true);
    celebrate(context);
    Navigator.of(context).pop();
  }

  List<Widget> _result(BuildContext context, AnswerCheck check) {
    final feedback = _feedback;
    if (_loading) {
      return [Text('Cevabın okunuyor...', style: context.text.bodyMedium)];
    }
    if (feedback != null) {
      return [
        if (feedback.strengths.isNotEmpty) ...[
          Text('İyi olanlar', style: context.text.titleLarge),
          const SizedBox(height: 4),
          for (final s in feedback.strengths) _Line(s),
          const SizedBox(height: 14),
        ],
        if (feedback.improvements.isNotEmpty) ...[
          Text('Bunları geliştir', style: context.text.titleLarge),
          const SizedBox(height: 4),
          for (final s in feedback.improvements) _Line(s),
          const SizedBox(height: 14),
        ],
        if (feedback.corrections.isNotEmpty) ...[
          CorrectionBox(corrections: feedback.corrections, showOriginal: true),
          const SizedBox(height: 18),
        ],
        if (feedback.betterAnswer.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Cevabının güçlü hali',
                  style: context.text.titleLarge,
                ),
              ),
              ListenButton(
                text: feedback.betterAnswer,
                language: _language.code,
              ),
            ],
          ),
          if (_language.isTurkish)
            Text(feedback.betterAnswer, style: context.text.bodyLarge)
          else
            TappableText(feedback.betterAnswer, technical: true),
        ],
      ];
    }
    return [
      if (_error != null) ...[
        Text(
          _error!,
          style: context.text.bodyMedium?.copyWith(color: context.colors.wrong),
        ),
        TextButton(onPressed: _evaluate, child: const Text('Tekrar dene')),
      ],
      Text(
        '${check.points.length} noktanın ${check.found} tanesine değindin',
        style: context.text.titleLarge,
      ),
      const SizedBox(height: 4),
      Text(
        'Bu hızlı kontrol yalnızca kelimelere bakar, cevabın doğruluğunu '
        'ölçmez. Kendin de örnek cevapla karşılaştır.',
        style: context.text.bodySmall,
      ),
      if (check.lengthNote.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(check.lengthNote, style: context.text.bodyMedium),
      ],
      if (check.corrections.isNotEmpty) ...[
        const SizedBox(height: 12),
        CorrectionBox(corrections: check.corrections, showOriginal: true),
      ],
    ];
  }
}

class AnswerField extends StatelessWidget {
  const AnswerField({
    super.key,
    required this.controller,
    required this.language,
  });
  final StudyLanguage language;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => SpeakField(
    controller: controller,
    language: language,
    minLines: 5,
    maxLines: 14,
    maxLength: maxAnswerLength,
    hint: language.isTurkish
        ? 'Türkçe yaz ya da konuş'
        : 'İngilizce yaz ya da konuş',
  );
}

class _Line extends StatelessWidget {
  const _Line(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: context.text.bodyLarge),
  );
}

class _PointRow extends StatelessWidget {
  const _PointRow({required this.label, required this.found});
  final String label;

  /// Henüz değerlendirilmediyse null.
  final bool? found;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            switch (found) {
              null => Icons.circle_outlined,
              true => Icons.check_circle_rounded,
              false => Icons.error_outline_rounded,
            },
            size: 20,
            color: switch (found) {
              null => c.muted,
              true => c.correct,
              false => c.wrong,
            },
            semanticLabel: switch (found) {
              null => null,
              true => 'Değinildi',
              false => 'Eksik',
            },
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: context.text.bodyMedium)),
        ],
      ),
    );
  }
}
