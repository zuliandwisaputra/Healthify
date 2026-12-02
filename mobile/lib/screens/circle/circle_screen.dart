import 'package:flutter/material.dart';

import '../../widgets/coming_soon_view.dart';

/// S7 Circle (dibuat di Fase 3).
class CircleScreen extends StatelessWidget {
  const CircleScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Health Circle')),
    body: const ComingSoonView(
      icon: Icons.groups_rounded,
      title: 'Health Circle segera hadir',
      description:
          'Gabung dengan keluarga lewat kode undangan, lihat aktivitas, dan '
          'saling colek.',
    ),
  );
}
