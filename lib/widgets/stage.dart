import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import 'stella.dart';
import 'stickers.dart';

/// Stella'nın yıldızlı sahnesi. Mülakatta rengi değişir.
class StellaStage extends StatelessWidget {
  const StellaStage({
    super.key,
    this.mood = StellaMood.idle,
    this.office = false,
    this.crop = StellaCrop.full,
    this.maxDrop = 0.12,
    this.children = const [],
  });

  final StellaMood mood;
  final bool office;
  final StellaCrop crop;

  /// Yüksek sahnede karakterin en çok ne kadar aşağı ineceği (oran).
  final double maxDrop;

  /// Sahnenin üstüne konan düğme ve yazılar.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: office ? const Color(0xFF3F74D6) : const Color(0xFF7656D0),
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: StarField(
              fill: office ? const Color(0xFF5E8FE8) : const Color(0xFF8E70E3),
              line: sun,
              seed: office ? 21 : 4,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            // Yüksek sahnede büyütmek yerine aşağı iner; saçları kesilmez.
            final full = box.maxWidth * 1.3;
            final drop = crop == StellaCrop.full
                ? (box.maxHeight - full).clamp(0.0, box.maxHeight * maxDrop)
                : 0.0;
            return AnimatedPadding(
              // Alttaki panel büyüyüp küçülürken karakter zıplamasın.
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(top: drop),
              child: StellaView(
                mood: mood,
                crop: crop,
                formal: office,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            );
          },
        ),
        ...children,
      ],
    ),
  );
}

/// Sahnenin üstündeki yuvarlak düğme.
class StageButton extends StatelessWidget {
  const StageButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: ink.withValues(alpha: 0.55),
      foregroundColor: Colors.white,
      disabledBackgroundColor: ink.withValues(alpha: 0.3),
      disabledForegroundColor: Colors.white54,
      minimumSize: const Size(44, 44),
    ),
    icon: Icon(icon, size: 22),
  );
}

/// Yazarak ya da konuşarak cevap verilen alan.
class SpeakField extends StatefulWidget {
  const SpeakField({
    super.key,
    required this.controller,
    required this.language,
    required this.hint,
    required this.maxLength,
    this.minLines = 1,
    this.maxLines = 4,
    this.onSend,
    this.onListening,
    this.enabled = true,
  });

  final TextEditingController controller;
  final StudyLanguage language;
  final String hint;
  final int maxLength;
  final int minLines;
  final int maxLines;

  /// Verilirse konuşma bitince ve klavyeden gönderilince çağrılır.
  final ValueChanged<String>? onSend;
  final ValueChanged<bool>? onListening;
  final bool enabled;

  @override
  State<SpeakField> createState() => _SpeakFieldState();
}

class _SpeakFieldState extends State<SpeakField> {
  bool _listening = false;
  bool _heard = false;
  String _before = '';

  void _setListening(bool on) {
    if (!mounted) return;
    setState(() => _listening = on);
    widget.onListening?.call(on);
  }

  Future<void> _toggle() async {
    final hearing = context.hearing;
    if (_listening) {
      _stopping = true;
      await hearing.stop();
      _stopping = false;
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    context.speech.stop().ignore(); // Kendi sesini duymasın.
    _before = widget.controller.text.trim();
    _heard = false;
    final opened = DateTime.now();
    // İzin penceresi dokunuşa bağlı olduğu için önce hiçbir şey beklenmez.
    final starting = hearing.start(
      language: widget.language.code,
      onText: (t) {
        if (!mounted) return;
        _heard = true;
        final text = [_before, t.trim()].where((s) => s.isNotEmpty).join(' ');
        widget.controller.value = TextEditingValue(
          text: text.length > widget.maxLength
              ? text.substring(0, widget.maxLength)
              : text,
          selection: TextSelection.collapsed(
            offset: text.length.clamp(0, widget.maxLength),
          ),
        );
      },
      onDone: () {
        _setListening(false);
        // Hiçbir şey duymadan anında kapanan mikrofon aslında açılamamıştır.
        final short = DateTime.now().difference(opened).inMilliseconds < 1200;
        if (!_heard && short && !_stopping) _explain(messenger);
        final text = widget.controller.text.trim();
        if (mounted && text.isNotEmpty && text != _before) {
          widget.onSend?.call(text);
        }
      },
    );
    _setListening(true);
    if (await starting) return;
    _setListening(false);
    _explain(messenger);
  }

  bool _stopping = false;

  void _explain(ScaffoldMessengerState? messenger) {
    if (messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Mikrofon açılamadı. İzni kontrol et ya da cevabını yaz.',
          ),
        ),
      );
  }

  @override
  void dispose() {
    if (_listening) _stopQuietly?.call();
    super.dispose();
  }

  VoidCallback? _stopQuietly;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hearing = context.hearing;
    _stopQuietly = () => hearing.stop().ignore();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: widget.controller,
            enabled: widget.enabled,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            keyboardType: widget.onSend == null
                ? TextInputType.multiline
                : TextInputType.text,
            textInputAction: widget.onSend == null
                ? TextInputAction.newline
                : TextInputAction.send,
            onSubmitted: widget.onSend,
            inputFormatters: [
              LengthLimitingTextInputFormatter(widget.maxLength),
            ],
            decoration: InputDecoration(
              hintText: _listening ? 'Dinliyorum...' : widget.hint,
            ),
          ),
        ),
        const SizedBox(width: 10),
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final send =
                widget.onSend != null &&
                !_listening &&
                widget.controller.text.trim().isNotEmpty;
            return IconButton.filled(
              tooltip: send
                  ? 'Gönder'
                  : _listening
                  ? 'Dinlemeyi bitir'
                  : 'Konuşarak cevapla',
              style: IconButton.styleFrom(
                backgroundColor: _listening ? c.wrong : sun,
                foregroundColor: _listening ? c.page : ink,
                minimumSize: const Size(52, 52),
                shape: const CircleBorder(),
              ),
              onPressed: !widget.enabled
                  ? null
                  : send
                  ? () => widget.onSend!(widget.controller.text)
                  : _toggle,
              icon: Icon(
                send
                    ? Icons.arrow_upward_rounded
                    : _listening
                    ? Icons.stop_rounded
                    : Icons.mic_rounded,
              ),
            );
          },
        ),
      ],
    );
  }
}
