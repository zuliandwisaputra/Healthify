import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/models/medication.dart';
import 'package:healthify/providers/medication_provider.dart';

import '../helpers/fakes.dart';

void main() {
  final now = DateTime(2026, 12, 3, 10);
  late FakeMedicationRepository repo;
  late MedicationProvider provider;

  setUp(() {
    repo = FakeMedicationRepository()
      ..doses = [testDose(id: 1, hour: 7), testDose(id: 2, hour: 19)];
    provider = MedicationProvider(repository: repo, clock: () => now);
  });

  test('memuat obat & dosis hari ini', () async {
    await provider.load();

    expect(provider.todayDoses, hasLength(2));
    expect(provider.adherence, (taken: 0, total: 2));
    expect(provider.nextDose?.id, 1);
    expect(provider.isOverdue(provider.todayDoses.first), isTrue);
    expect(provider.isOverdue(provider.todayDoses.last), isFalse);
  });

  test('tandai diminum → kepatuhan & dosis berikutnya berubah', () async {
    await provider.load();

    final ok = await provider.markDose(
      provider.todayDoses.first,
      DoseStatus.taken,
    );

    expect(ok, isTrue);
    expect(provider.todayDoses.first.status, DoseStatus.taken);
    expect(provider.adherence, (taken: 1, total: 2));
    expect(provider.nextDose?.id, 2);
  });

  test('gagal menandai → tampilan dikembalikan & pesan error', () async {
    await provider.load();
    repo.doseError = offlineError;
    var sawOptimisticTaken = false;
    provider.addListener(() {
      if (provider.todayDoses.first.status == DoseStatus.taken) {
        sawOptimisticTaken = true;
      }
    });

    final ok = await provider.markDose(
      provider.todayDoses.first,
      DoseStatus.taken,
    );

    expect(ok, isFalse);
    expect(sawOptimisticTaken, isTrue, reason: 'tampilan langsung berubah');
    expect(provider.todayDoses.first.status, DoseStatus.pending);
    expect(provider.errorMessage, 'Tidak bisa terhubung ke server.');
  });

  test('tambah, ubah, hapus obat (CRUD)', () async {
    await provider.load();
    final input = MedicationInput(
      name: 'Metformin',
      dosage: '500 mg',
      startDate: DateTime(2026, 12, 3),
      daysOfWeek: const [1, 2, 3, 4, 5, 6, 7],
      times: const ['19:00', '07:00'],
    );

    expect(await provider.createMedication(input), isTrue);
    expect(provider.medications.single.name, 'Metformin');
    expect(provider.medications.single.times, ['07:00', '19:00']);

    final id = provider.medications.single.id;
    final changed = MedicationInput(
      name: 'Metformin XR',
      startDate: DateTime(2026, 12, 3),
      daysOfWeek: const [1],
      times: const ['08:00'],
    );
    expect(await provider.updateMedication(id, changed), isTrue);
    expect(provider.medicationById(id)?.name, 'Metformin XR');

    expect(await provider.deleteMedication(id), isTrue);
    expect(provider.medications, isEmpty);
  });

  test('gagal memuat → state error', () async {
    repo.error = offlineError;

    await provider.load();

    expect(provider.errorMessage, 'Tidak bisa terhubung ke server.');
    expect(provider.todayDoses, isEmpty);
  });

  test('body request obat rapi: hari & jam terurut, teks kosong jadi null', () {
    final json = MedicationInput(
      name: 'Vitamin D3',
      dosage: '  ',
      startDate: DateTime(2026, 12, 3),
      daysOfWeek: const [7, 1],
      times: const ['20:00', '08:00'],
    ).toJson();

    expect(json['dosage'], isNull);
    expect(json['days_of_week'], [1, 7]);
    expect(json['times'], ['08:00', '20:00']);
    expect(json['start_date'], '2026-12-03');
  });
}
