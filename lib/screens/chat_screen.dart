import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/chat_message.dart';
import '../models/content.dart';
import '../services/tutor.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/correction_box.dart';
import '../widgets/tappable_text.dart';
import 'chat_summary_screen.dart';
import '../widgets/stickers.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.scenario});
  final Scenario scenario;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _messages = [];
  bool _started = false;
  bool _waiting = false;
  bool _finished = false;
  String? _error;

  String get _id => widget.scenario.id;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _messages = [...context.appRead.chat(_id)];
    if (_messages.isEmpty) _messages = [_opening()];
    _finished = _reachedEnd();
    // Cevap beklerken ekran kapandıysa son mesaj kullanıcınındır; tekrar denenebilir.
    if (_messages.last.fromUser) _error = 'Son mesajına cevap gelmemişti.';
    _scrollToEnd(animate: false);
  }

  ChatMessage _opening() => ChatMessage(
    fromUser: false,
    text: widget.scenario.opening.en,
    translation: widget.scenario.opening.tr,
    suggestions: widget.scenario.opening.suggestions,
  );

  bool _reachedEnd() =>
      !AppScope.read(context).tutor.isLive &&
      widget.scenario.turns.isNotEmpty &&
      _messages.where((m) => !m.fromUser).length > widget.scenario.turns.length;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (animate && !MediaQuery.disableAnimationsOf(context)) {
        _scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(end);
      }
    });
  }

  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _waiting || _finished) return;
    _input.clear();
    setState(() {
      // Cevapsız kalmış mesajın yerine yenisi geçer.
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
    });
    app.setChat(_id, _messages);
    _scrollToEnd();
    try {
      final reply = await scope.tutor.reply(
        scenario: widget.scenario,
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
      app.setChat(_id, _messages);
      app.addXp(2);
    } on TutorException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Bir şeyler ters gitti. Tekrar dene.');
    }
    _scrollToEnd();
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _waiting = false;
      _error = message;
    });
  }

  void _openSummary() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatSummaryScreen(
          scenario: widget.scenario,
          history: List.of(_messages),
        ),
      ),
    );
  }

  void _restart() {
    context.appRead.clearChat(_id);
    setState(() {
      _messages = [_opening()];
      _finished = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final last = _messages.last;
    final live = AppScope.of(context).tutor.isLive;
    final suggestions = !_waiting && !_finished && !last.fromUser
        ? last.suggestions
        : const <String>[];
    final canSummarize =
        _messages.where((m) => m.fromUser).length >= 2 && !last.fromUser;
    return StarScaffold(
      appBar: AppBar(
        title: Text(widget.scenario.title),
        actions: [
          if (canSummarize)
            TextButton(
              onPressed: _waiting ? null : _openSummary,
              child: const Text('Özet'),
            ),
          IconButton(
            tooltip: 'Baştan başla',
            onPressed: _waiting ? null : _restart,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageWidth(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  if (live)
                    Text(
                      'Kişisel bilgilerini paylaşma, yapay zekâ hata yapabilir.',
                      style: context.text.bodySmall,
                    ),
                  for (final m in _messages)
                    m.fromUser
                        ? _UserMessage(message: m)
                        : _BotMessage(
                            message: m,
                            technical: widget.scenario.isWork,
                          ),
                  if (_waiting) const _Typing(),
                  if (_error != null)
                    _ErrorRow(message: _error!, onRetry: _requestReply),
                  if (_finished)
                    _Finished(onRestart: _restart, onSummary: _openSummary),
                ],
              ),
            ),
          ),
          if (!_finished)
            BottomBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (suggestions.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in suggestions)
                          _Suggestion(text: s, onTap: () => _send(s)),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          minLines: 1,
                          maxLines: 4,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(
                              ChatMessage.maxLength,
                            ),
                          ],
                          textInputAction: TextInputAction.send,
                          onSubmitted: _send,
                          decoration: const InputDecoration(
                            hintText: 'İngilizce yaz...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Gönder',
                        style: IconButton.styleFrom(
                          backgroundColor: context.colors.text,
                          foregroundColor: context.colors.page,
                          minimumSize: const Size(52, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _waiting ? null : () => _send(_input.text),
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BotMessage extends StatefulWidget {
  const _BotMessage({required this.message, required this.technical});
  final ChatMessage message;
  final bool technical;

  @override
  State<_BotMessage> createState() => _BotMessageState();
}

class _BotMessageState extends State<_BotMessage> {
  bool _showTranslation = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 14, right: 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TappableText(
            m.text,
            style: context.text.bodyLarge,
            technical: widget.technical,
          ),
          if (_showTranslation)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                m.translation,
                style: context.text.bodyMedium?.copyWith(color: c.muted),
              ),
            ),
          Row(
            children: [
              Transform.translate(
                offset: const Offset(-12, 0),
                child: ListenButton(text: m.text, color: c.muted, size: 22),
              ),
              if (m.translation.isNotEmpty)
                Transform.translate(
                  offset: const Offset(-14, 0),
                  child: TextButton(
                    onPressed: () =>
                        setState(() => _showTranslation = !_showTranslation),
                    style: TextButton.styleFrom(
                      foregroundColor: c.muted,
                      textStyle: context.text.labelMedium,
                    ),
                    child: Text(
                      _showTranslation ? 'Türkçeyi gizle' : 'Türkçesi',
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UserMessage extends StatelessWidget {
  const _UserMessage({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: c.text,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
            ),
            child: Text(
              message.text,
              style: context.text.bodyLarge?.copyWith(color: c.page),
            ),
          ),
          if (message.corrections.isNotEmpty) ...[
            const SizedBox(height: 6),
            CorrectionBox(corrections: message.corrections),
          ],
        ],
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.page,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: context.colors.line, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Text(text, style: context.text.labelMedium),
      ),
    ),
  );
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Text(
      'Stella yazıyor...',
      style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
    ),
  );
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    decoration: BoxDecoration(
      color: context.colors.wrongPanel,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Expanded(child: Text(message, style: context.text.bodyMedium)),
        TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
      ],
    ),
  );
}

class _Finished extends StatelessWidget {
  const _Finished({required this.onRestart, required this.onSummary});
  final VoidCallback onRestart;
  final VoidCallback onSummary;

  @override
  Widget build(BuildContext context) => EmptyState(
    title: 'Senaryo tamamlandı',
    body: 'Hatalarını ve bu sohbetten öğrenebileceğin kelimeleri gör.',
    action: Column(
      children: [
        FilledButton(onPressed: onSummary, child: const Text('Özeti gör')),
        TextButton(onPressed: onRestart, child: const Text('Baştan başla')),
      ],
    ),
  );
}
