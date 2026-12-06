import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/app/theme.dart';
import 'package:healthify/core/api_client.dart';
import 'package:healthify/models/server_status.dart';
import 'package:healthify/repositories/system_repo.dart';
import 'package:healthify/screens/setup/setup_check_screen.dart';

import '../helpers/fakes.dart';

/// Repository palsu: hasil ping dikendalikan lewat [Completer] per panggilan.
class _FakeSystemRepository implements SystemRepository {
  final List<Completer<ServerStatus>> calls = [];

  @override
  String get baseUrl => 'http://test/api';

  @override
  Future<ServerStatus> ping() {
    final completer = Completer<ServerStatus>();
    calls.add(completer);
    return completer.future;
  }
}

final _status = ServerStatus(
  app: 'Healthify',
  laravelVersion: '13.45.0',
  serverTime: DateTime.utc(2026, 12, 2, 5, 30),
);

Widget _app(SystemRepository repo) => MaterialApp(
  theme: AppTheme.light,
  home: SetupCheckScreen(repository: repo),
);

void main() {
  testWidgets('menampilkan loading lalu status terhubung', (tester) async {
    usePhoneScreen(tester);
    final repo = _FakeSystemRepository();
    await tester.pumpWidget(_app(repo));

    expect(find.text('Menghubungi server…'), findsOneWidget);
    expect(find.text('API: http://test/api'), findsOneWidget);
    // Tombol dinonaktifkan selama loading.
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);

    repo.calls.single.complete(_status);
    await tester.pumpAndSettle();

    expect(find.text('Terhubung ke server'), findsOneWidget);
    expect(find.text('Laravel: 13.45.0'), findsOneWidget);
    expect(find.text('Menghubungi server…'), findsNothing);
  });

  testWidgets('menampilkan pesan error dan bisa cek ulang', (tester) async {
    usePhoneScreen(tester);
    final repo = _FakeSystemRepository();
    await tester.pumpWidget(_app(repo));

    repo.calls.single.completeError(
      const ApiException('Tidak bisa terhubung ke server.'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum terhubung'), findsOneWidget);
    expect(find.text('Tidak bisa terhubung ke server.'), findsOneWidget);

    await tester.tap(find.text('Cek ulang'));
    await tester.pump();
    expect(repo.calls, hasLength(2));
    expect(find.text('Menghubungi server…'), findsOneWidget);

    repo.calls.last.complete(_status);
    await tester.pumpAndSettle();
    expect(find.text('Terhubung ke server'), findsOneWidget);
  });

  testWidgets('tombol utama memenuhi target sentuh 48 dp', (tester) async {
    usePhoneScreen(tester);
    final repo = _FakeSystemRepository();
    await tester.pumpWidget(_app(repo));
    repo.calls.single.complete(_status);
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });
}
