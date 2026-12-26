import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding_screen.dart' show dailyGoals;
import '../widgets/stickers.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final hasOverride = AppScope.of(context).tutorOverride != null;
    return StarScaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            _SettingRow(
              title: 'Adın',
              value: app.name.isEmpty ? 'Ekle' : app.name,
              onTap: () => _editName(context),
            ),
            _SettingRow(
              title: 'Seviye',
              value: '${app.level.id}, ${app.level.name}',
              onTap: () => _pickLevel(context),
            ),
            _SettingRow(
              title: 'Günlük hedef',
              value: '${app.dailyGoal} puan',
              onTap: () => _pickGoal(context),
            ),
            _SettingRow(
              title: 'Görünüm',
              value: _appearanceLabel(app.appearance),
              onTap: () => _pickAppearance(context),
            ),
            if (!hasOverride)
              _SettingRow(
                title: 'Sohbet botu',
                value: app.apiKey.isEmpty ? 'Pratik modu' : app.model,
                onTap: () => showApiKeySheet(context),
              ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.wrong,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => _confirmReset(context),
                child: const Text('Bütün verileri sil'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _appearanceLabel(AppearanceMode m) => switch (m) {
    AppearanceMode.system => 'Telefonla aynı',
    AppearanceMode.light => 'Açık',
    AppearanceMode.dark => 'Koyu',
  };

  Future<void> _editName(BuildContext context) async {
    final app = context.appRead;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: app.name),
    );
    if (name != null) app.updateSettings(name: name);
  }

  void _pickLevel(BuildContext context) {
    final app = context.appRead;
    _showOptions(context, 'Seviye', [
      for (final l in app.content.levels)
        (
          label: '${l.id}, ${l.name}',
          detail: l.goal,
          selected: l.id == app.levelId,
          apply: () => app.updateSettings(levelId: l.id),
        ),
    ]);
  }

  void _pickGoal(BuildContext context) {
    final app = context.appRead;
    _showOptions(context, 'Günlük hedef', [
      for (final (xp, label, detail) in dailyGoals)
        (
          label: '$label, $xp puan',
          detail: detail,
          selected: xp == app.dailyGoal,
          apply: () => app.updateSettings(dailyGoal: xp),
        ),
    ]);
  }

  void _pickAppearance(BuildContext context) {
    final app = context.appRead;
    _showOptions(context, 'Görünüm', [
      for (final m in AppearanceMode.values)
        (
          label: _appearanceLabel(m),
          detail: null,
          selected: m == app.appearance,
          apply: () => app.updateSettings(appearance: m),
        ),
    ]);
  }

  void _showOptions(
    BuildContext context,
    String title,
    List<({String label, String? detail, bool selected, VoidCallback apply})>
    options,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.headlineMedium),
              const SizedBox(height: 14),
              for (final o in options) ...[
                ChoiceTile(
                  label: o.label,
                  subtitle: o.detail,
                  selected: o.selected,
                  onTap: () {
                    o.apply();
                    Navigator.of(context).pop();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final app = context.appRead;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bütün veriler silinsin mi?'),
        content: const Text(
          'Kelime defterin, puanların ve sohbetlerin bu cihazdan silinir. '
          'Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Verileri sil'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
        ],
      ),
    );
    if (!(sure ?? false) || !context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    app.resetAll();
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Adın'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      textCapitalization: TextCapitalization.words,
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Vazgeç'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Kaydet')),
    ],
  );
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.colors.line)),
      ),
      child: Row(
        children: [
          Text(title, style: context.text.bodyLarge),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.muted,
              ),
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.colors.muted),
        ],
      ),
    ),
  );
}

/// Gemini API anahtarının girildiği sayfa.
Future<void> showApiKeySheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => const _ApiKeySheet(),
    );

class _ApiKeySheet extends StatefulWidget {
  const _ApiKeySheet();

  @override
  State<_ApiKeySheet> createState() => _ApiKeySheetState();
}

class _ApiKeySheetState extends State<_ApiKeySheet> {
  late final _key = TextEditingController(text: context.appRead.apiKey);
  late final _model = TextEditingController(text: context.appRead.model);

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  void _save({bool remove = false}) {
    context.appRead.updateSettings(
      apiKey: remove ? '' : _key.text,
      model: _model.text,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final hasKey = context.app.apiKey.isNotEmpty;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Yapay zekâ ile sohbet', style: context.text.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'aistudio.google.com adresinden ücretsiz bir Gemini API anahtarı '
              'alıp buraya yapıştır. Anahtar yalnızca bu cihazda saklanır. '
              'Ücretsiz kullanımda Google mesajlarını ürünlerini geliştirmek '
              'için kullanabilir, özel bilgi yazma.',
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.muted,
              ),
            ),
            const SizedBox(height: 16),
            LabeledField(
              label: 'API anahtarı',
              controller: _key,
              obscure: true,
              autocorrect: false,
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: 'Model',
              controller: _model,
              autocorrect: false,
              action: TextInputAction.done,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Kaydet')),
            if (hasKey)
              TextButton(
                onPressed: () => _save(remove: true),
                child: const Text('Anahtarı kaldır'),
              ),
          ],
        ),
      ),
    );
  }
}
