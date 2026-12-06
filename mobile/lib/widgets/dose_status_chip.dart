import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/medication.dart';

/// Status dosis selalu berupa ikon + teks (tidak hanya warna).
class DoseStatusChip extends StatelessWidget {
  const DoseStatusChip({super.key, required this.status});

  final DoseStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = AppPalette.of(context);
    final (icon, color) = switch (status) {
      DoseStatus.taken => (Icons.check_circle_rounded, p.greenText),
      DoseStatus.skipped => (Icons.remove_circle_outline_rounded, p.label2),
      DoseStatus.missed => (Icons.error_rounded, scheme.error),
      DoseStatus.pending => (Icons.schedule_rounded, p.label2),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 4),
        Text(
          status.label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}
