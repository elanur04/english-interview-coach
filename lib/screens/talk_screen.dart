import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/exercises.dart';
import '../models/chat_message.dart';
import '../models/content.dart';
import '../services/speech.dart';
import '../services/tutor.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/correction_box.dart';
import '../widgets/stage.dart';
import '../widgets/stella.dart';
import '../widgets/tappable_text.dart';
import 'chat_screen.dart';
import 'chat_summary_screen.dart';
import '../widgets/stickers.dart';

/// Stella ile görüntülü konuşma: o konuşur, altyazısı akar, kullanıcı
/// mikrofonla ya da yazarak cevap verir. Düzeltmeler cevabın altında çıkar.
class TalkScreen extends StatefulWidget {
  const TalkScreen({super.key, required this.scenario, this.unit});

  final Scenario scenario;

  /// Ünitenin konuşma dersiyse bitince ders tamamlanmış sayılır.
  final Unit? unit;

  @override
  State<TalkScreen> createState() => _TalkScreenState();
}

class _TalkScreenState extends State<TalkScreen> {
  final _input = TextEditingController();
  List<ChatMessage> _messages = [];
  bool _started = false;
  bool _waiting = false;
  bool _listening = false;
  bool _finished = false;
  bool _counted = false;
  bool _translated = false;
  bool _warned = false;
  bool _sound = true;
  String? _error;
  late Speech _speech;

  Scenario get _scenario => widget.scenario;
  int get _said => _messages.where((m) => m.fromUser).length;

  /// Ünite konuşması en az bu kadar cevapla tamamlanır.
  static const _enough = 4;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speech = context.speech;
    if (_started) return;
    _started = true;
    _load();
    if (_messages.length == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _say());
    }
  }

  void _load() {
    _messages = [...context.appRead.chat(_scenario.id)];
    if (_messages.isEmpty) _messages = [_opening()];
    _error = _messages.last.fromUser ? 'Son mesajına cevap gelmemişti.' : null;
    _finished = _reachedEnd();
  }

  ChatMessage _opening() => ChatMessage(
    fromUser: false,
    text: _scenario.opening.en,
    translation: _scenario.opening.tr,
    suggestions: _scenario.opening.suggestions,
  );

  bool _reachedEnd() =>
      !AppScope.read(context).tutor.isLive &&
      _scenario.turns.isNotEmpty &&
      _messages.where((m) => !m.fromUser).length > _scenario.turns.length;

  @override
  void dispose() {
    _speech.stop().ignore();
    _input.dispose();
    super.dispose();
  }

  Future<void> _say() async {
    if (!mounted || !_sound) return;
    final last = _messages.lastWhere((m) => !m.fromUser);
    // Ses yoksa nasıl yükleneceği konuşma başına bir kez anlatılır.
    if (_warned) {
      await _speech.speak(last.text);
    } else {
      _warned = true;
      await speakOrExplain(context, last.text);
    }
  }

  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _waiting || _finished) return;
    _input.clear();
    FocusScope.of(context).unfocus();
    _speech.stop().ignore();
    setState(() {
      if (_messages.last.fromUser) _messages.removeLast();
      _messages.add(ChatMessage(fromUser: true, text: trimmed));
    });
    _requestReply();
  }

  Future<void> _requestReply() async {
    final scope = AppScope.read(context);
    final app = scope.notifier!;
    setState(() {
      _waiting = true;
      _error = null;
      _translated = false;
    });
    app.setChat(_scenario.id, _messages);
    try {
      final reply = await scope.tutor.reply(
        scenario: _scenario,
        learner: app.learner,
        history: _messages,
      );
      if (!mounted) return;
      setState(() {
        _messages[_messages.length - 1] = _messages.last.withCorrections(
          reply.corrections,
        );
        _messages.add(reply.message);
        _finished = reply.finished;
        _waiting = false;
      });
      app
        ..setChat(_scenario.id, _messages)
        ..addXp(2);
      _countLesson();
      await _say();
    } on TutorException catch (e) {
      _fail(e.message);
    } catch (e) {
      debugPrint('Cevap alınamadı: $e');
      _fail('Cevap alınamadı. İnternetini kontrol edip tekrar dene.');
    }
  }

  void _countLesson() {
    final unit = widget.unit;
    if (unit == null || _counted || _said < _enough) return;
    _counted = true;
    final mine = _messages.where((m) => m.fromUser).toList();
    final clean = mine.where((m) => m.corrections.isEmpty).length;
    context.appRead.completeLesson(
      unit,
      LessonKind.talk,
      (100 * clean / mine.length).round(),
    );
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _waiting = false;
      _error = message;
    });
  }

  void _restart() {
    _speech.stop().ignore();
    context.appRead.clearChat(_scenario.id);
    setState(() {
      _messages = [_opening()];
      _finished = false;
      _error = null;
    });
    _say();
  }

  Future<void> _openText() async {
    _speech.stop().ignore();
    context.appRead.setChat(_scenario.id, _messages);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChatScreen(scenario: _scenario)),
    );
    if (mounted) setState(_load);
  }

  void _openSummary() {
    _speech.stop().ignore();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatSummaryScreen(scenario: _scenario, history: List.of(_messages)),
      ),
    );
  }

  StellaMood get _mood => _waiting
      ? StellaMood.thinking
      : _listening
      ? StellaMood.listening
      : _finished
      ? StellaMood.happy
      : StellaMood.idle;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return StarScaffold(
      body: Column(
        children: [
          Expanded(
            child: StellaStage(
              mood: _mood,
              children: [
                Positioned(
                  top: top + 8,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      StageButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Konuşmayı kapat',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      StageButton(
                        icon: _sound
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        tooltip: _sound ? 'Sesi kapat' : 'Sesi aç',
                        onTap: () {
                          setState(() => _sound = !_sound);
                          if (!_sound) _speech.stop().ignore();
                        },
                      ),
                      const SizedBox(width: 8),
                      StageButton(
                        icon: Icons.restart_alt_rounded,
                        tooltip: 'Baştan başla',
                        onTap: _waiting || _listening ? null : _restart,
                      ),
                      const SizedBox(width: 8),
                      StageButton(
                        icon: Icons.notes_rounded,
                        tooltip: 'Konuşma metni',
                        onTap: _waiting || _listening ? null : _openText,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _panel(context),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context) {
    final c = context.colors;
    final height = MediaQuery.sizeOf(context).height;
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: height * 0.56),
      transform: Matrix4.translationValues(0, -22, 0),
      decoration: BoxDecoration(
        color: c.page,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: PageWidth(
          shrink: true,
          child: ConstrainedBox(
            // Kısa cümlelerde de panel aynı boyda kalır, sahne oynamaz.
            constraints: BoxConstraints(minHeight: height * 0.32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _caption(context),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                  child: _finished ? _done() : _answer(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _caption(BuildContext context) {
    final c = context.colors;
    final spoken = _messages.lastWhere((m) => !m.fromUser);
    final mine = _messages.where((m) => m.fromUser).lastOrNull;
    final muted = context.text.bodyMedium?.copyWith(color: c.muted);
    return [
      if (mine != null) ...[
        Text('Sen: ${mine.text}', style: muted),
        if (mine.corrections.isNotEmpty) ...[
          const SizedBox(height: 8),
          CorrectionBox(corrections: mine.corrections),
        ],
        const SizedBox(height: 14),
      ],
      if (_waiting)
        Text('Stella düşünüyor...', style: context.text.titleLarge)
      else ...[
        TappableText(
          spoken.text,
          style: context.text.titleLarge?.copyWith(height: 1.35),
          technical: _scenario.isWork,
        ),
        if (_translated)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(spoken.translation, style: muted),
          ),
        Transform.translate(
          offset: const Offset(-12, 0),
          child: Row(
            children: [
              ListenButton(text: spoken.text, color: c.muted, size: 22),
              ListenButton(
                text: spoken.text,
                color: c.muted,
                size: 22,
                slow: true,
              ),
              if (spoken.translation.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _translated = !_translated),
                  style: TextButton.styleFrom(foregroundColor: c.muted),
                  child: Text(_translated ? 'Türkçeyi gizle' : 'Türkçesi'),
                ),
            ],
          ),
        ),
      ],
      if (_error != null)
        Row(
          children: [
            Expanded(
              child: Text(
                _error!,
                style: context.text.bodyMedium?.copyWith(color: c.wrong),
              ),
            ),
            TextButton(
              onPressed: _requestReply,
              child: const Text('Tekrar dene'),
            ),
          ],
        ),
    ];
  }

  Widget _answer(BuildContext context) {
    final last = _messages.last;
    final suggestions = _waiting || _listening || last.fromUser
        ? const <String>[]
        : last.suggestions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (suggestions.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in suggestions) ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: context.text.labelMedium,
                    ),
                    onPressed: () => _send(s),
                    child: Text(s),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        SpeakField(
          controller: _input,
          language: StudyLanguage.english,
          hint: 'İngilizce yaz ya da konuş',
          maxLength: ChatMessage.maxLength,
          onSend: _send,
          enabled: !_waiting,
          onListening: (on) => setState(() => _listening = on),
        ),
        if (_said >= 2 && !_waiting && !_listening)
          Center(
            child: TextButton(
              onPressed: _openSummary,
              child: const Text('Bitir ve özeti gör'),
            ),
          ),
      ],
    );
  }

  Widget _done() => Row(
    children: [
      Expanded(
        child: OutlinedButton(onPressed: _restart, child: const Text('Baştan')),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 2,
        child: FilledButton(
          onPressed: _openSummary,
          child: const Text('Özeti gör'),
        ),
      ),
    ],
  );
}
