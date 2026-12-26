import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';
import '../theme.dart';

/// Düzeltmeleri Türkçe açıklamasıyla gösterir.
class CorrectionBox extends StatelessWidget {
  const CorrectionBox({
    super.key,
    required this.corrections,
    this.showOriginal = false,
  });

  final List<Correction> corrections;

  /// Yanlış hali de üstte gösterilsin mi? Sohbette kullanıcının mesajı zaten
  /// hemen yukarıda olduğu için gerekmez.
  final bool showOriginal;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.correctPanel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!showOriginal)
            Text('Daha doğrusu', style: context.text.labelSmall),
          for (final (i, x) in corrections.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            if (showOriginal && x.original.isNotEmpty)
              Text(
                x.original,
                style: context.text.bodyMedium?.copyWith(
                  decoration: TextDecoration.lineThrough,
                  decorationColor: c.wrong,
                ),
              ),
            Text(x.corrected, style: context.text.titleMedium),
            if (x.explanation.isNotEmpty)
              Text(
                x.explanation,
                style: context.text.bodySmall?.copyWith(color: c.text),
              ),
          ],
        ],
      ),
    );
  }
}
