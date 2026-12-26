import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/stickers.dart';

/// Dokuz alanın folyo kartları. İki sütunlu, dar ekranda da rahat okunur.
class TrackGrid extends StatelessWidget {
  const TrackGrid({super.key, required this.onPick, this.selected = ''});

  final ValueChanged<Track> onPick;
  final String selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        for (final t in context.app.content.tracks) ...[
          ChoiceTile(
            label: t.name,
            subtitle: t.description,
            selected: t.id == selected,
            onTap: () => onPick(t),
            leading: Sticker(trackStyle(t.id).sticker, size: 54, turn: -5),
            trailing: t.id == selected
                ? Icon(Icons.check_circle_rounded, color: c.text)
                : null,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class TrackPickerScreen extends StatelessWidget {
  const TrackPickerScreen({super.key});

  @override
  Widget build(BuildContext context) => StarScaffold(
    appBar: AppBar(title: const Text('Alanını seç')),
    body: PageWidth(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Text(
            'Yol haritan ve mülakat soruların bu alana göre hazırlanır. '
            'Alan değiştirince ilerlemen silinmez.',
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.muted,
            ),
          ),
          const SizedBox(height: 18),
          TrackGrid(
            selected: context.app.trackId,
            onPick: (t) {
              context.appRead.chooseTrack(t);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    ),
  );
}
