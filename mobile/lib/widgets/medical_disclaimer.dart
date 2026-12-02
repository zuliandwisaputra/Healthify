import 'package:flutter/material.dart';

/// Teks penafian wajib di Onboarding dan Profil (PRD bagian 9).
class MedicalDisclaimer extends StatelessWidget {
  const MedicalDisclaimer({super.key});

  static const text =
      'Healthify bukan alat medis. Konsultasikan kondisi kesehatan ke tenaga '
      'medis.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
