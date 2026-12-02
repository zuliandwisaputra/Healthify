import 'package:flutter/material.dart';

import '../widgets/coming_soon_view.dart';

/// S5 Catat Harian (dibuat di Fase 2).
class LogScreen extends StatelessWidget {
  const LogScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Catat Harian')),
    body: const ComingSoonView(
      icon: Icons.edit_note_rounded,
      title: 'Catat harian segera hadir',
      description:
          'Langkah dari sensor, air, tidur, berat badan, dan mood dalam '
          'beberapa ketukan.',
    ),
  );
}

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

/// S10 Obat (dibuat di Fase 2).
class MedicationScreen extends StatelessWidget {
  const MedicationScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Obat')),
    body: const ComingSoonView(
      icon: Icons.medication_rounded,
      title: 'Pengingat obat segera hadir',
      description:
          'Jadwal obat, tandai sudah diminum, dan pendamping diberi tahu jika '
          'terlewat.',
    ),
  );
}
