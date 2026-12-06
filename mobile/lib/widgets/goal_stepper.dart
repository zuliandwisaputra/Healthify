import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'surface.dart';

/// Baris target dengan tombol − / + berukuran 48 dp (ramah orang tua,
/// lebih mudah daripada slider).
class GoalStepper extends StatelessWidget {
  const GoalStepper({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.display,
    required this.step,
    required this.min,
    required this.max,
    required this.onChanged,
    this.color,
  });

  /// Warna kategori ikon (mis. oranye untuk langkah).
  final Color? color;

  final IconData icon;
  final String label;
  final int value;
  final String display;
  final int step;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            TintIcon(
              icon: icon,
              color: color ?? AppPalette.of(context).green,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text(display, style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Kurangi $label',
              onPressed: value - step >= min
                  ? () => onChanged(value - step)
                  : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Tambah $label',
              onPressed: value + step <= max
                  ? () => onChanged(value + step)
                  : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
