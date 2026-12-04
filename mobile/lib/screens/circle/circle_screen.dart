import 'package:flutter/material.dart';

import '../../widgets/coming_soon_view.dart';
import '../../widgets/surface.dart';

/// S7 Circle (dibuat di Fase 3).
class CircleScreen extends StatelessWidget {
  const CircleScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    headerStatusBar: true,
    body: ListView(
      padding: EdgeInsets.only(bottom: bodyPadding(context).bottom),
      children: const [
        LeafHeader(
          child: HeaderBar(eyebrow: 'Keluarga & teman', title: 'Health Circle'),
        ),
        SizedBox(height: 8),
        ComingSoonView(
          icon: Icons.groups_rounded,
          title: 'Health Circle segera hadir',
          description:
              'Gabung dengan keluarga lewat kode undangan, lihat aktivitas, '
              'dan saling colek.',
        ),
      ],
    ),
  );
}
