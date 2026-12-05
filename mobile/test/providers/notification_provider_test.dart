import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/api_client.dart';
import 'package:healthify/core/fcm_service.dart';
import 'package:healthify/core/load_state.dart';
import 'package:healthify/providers/auth_provider.dart';
import 'package:healthify/providers/notification_provider.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeAuthRepository authRepo;
  late FakeNotificationRepository repo;
  late FakePushService push;
  late NotificationProvider provider;

  setUp(() {
    authRepo = FakeAuthRepository();
    repo = FakeNotificationRepository()
      ..items = [
        testNotification(id: 3),
        testNotification(id: 2, read: true),
        testNotification(id: 1),
      ];
    push = FakePushService();
    provider = NotificationProvider(repository: repo, push: push);
  });

  tearDown(() => provider.dispose());

  /// AuthProvider yang terhubung seperti ChangeNotifierProxyProvider di main.
  Future<AuthProvider> connectAuth({bool loggedIn = true}) async {
    final prefs = await createTestPrefs();
    if (loggedIn) {
      await prefs.saveAuthToken('1|token');
      await prefs.saveUserProfile(testUser(profileCompleted: true));
    }
    final auth = AuthProvider(
      repository: authRepo,
      prefs: prefs,
      splashMinDuration: Duration.zero,
    );
    auth.addListener(() => provider.updateAuth(auth));
    provider.updateAuth(auth);
    await auth.init();
    await pumpEventQueue();
    return auth;
  }

  group('FCM (alamat HP)', () {
    test(
      'login → HP didaftarkan & FID dikirim ke server sekali saja',
      () async {
        await connectAuth();

        expect(push.registerCalls, 1);
        expect(repo.registered, ['fid-test-1']);

        // Firebase memberi FID yang sama lagi → tidak dikirim ulang.
        push.emitRegistered('fid-test-1');
        await pumpEventQueue();
        expect(repo.registered, ['fid-test-1']);

        // FID berganti → dikirim lagi.
        push.emitRegistered('fid-test-2');
        await pumpEventQueue();
        expect(repo.registered, ['fid-test-1', 'fid-test-2']);
      },
    );

    test('FID yang datang sebelum login tidak dikirim', () async {
      await connectAuth(loggedIn: false);

      push.emitRegistered('fid-anonim');
      await pumpEventQueue();

      expect(push.registerCalls, 0);
      expect(repo.registered, isEmpty);
    });

    test('gagal kirim FID (offline) tidak membuat error di layar', () async {
      repo.error = const ApiException('Tidak dapat terhubung ke server.');

      await connectAuth();

      expect(repo.registered, isEmpty);
      expect(provider.state, LoadState.error);
    });

    test(
      'logout → FID dihapus di server lalu pendaftaran HP dicabut',
      () async {
        final auth = await connectAuth();
        expect(provider.items, hasLength(3));

        await auth.logout();
        await pumpEventQueue();

        expect(repo.unregistered, ['fid-test-1']);
        expect(push.unregisterCalls, 1);
        expect(authRepo.signOutCalls, 1);
        expect(provider.items, isEmpty);
        expect(provider.unreadCount, 0);
      },
    );

    test('sesi berakhir (401) → pendaftaran HP dicabut tanpa API', () async {
      await connectAuth();

      authRepo.simulateUnauthorized();
      await pumpEventQueue();

      expect(push.unregisterCalls, 1);
      expect(repo.unregistered, isEmpty);
      expect(provider.items, isEmpty);
    });
  });

  group('Deep link', () {
    test(
      'notifikasi diketuk → ditandai dibaca & rute disimpan untuk HomeShell',
      () async {
        await connectAuth();

        push.tapNotification('/circle/challenge/5', notificationId: 3);
        await pumpEventQueue();

        expect(provider.pendingRoute, '/circle/challenge/5');
        expect(provider.takePendingRoute(), '/circle/challenge/5');
        expect(provider.pendingRoute, isNull);
        expect(repo.markedRead, [3]);
        expect(provider.unreadCount, 1);
      },
    );

    test(
      'notifikasi yang belum ada di daftar → server lalu muat ulang',
      () async {
        await connectAuth();
        repo.items = [testNotification(id: 4), ...repo.items];

        push.tapNotification('/medication', notificationId: 4);
        await pumpEventQueue();

        expect(repo.markedRead, [4]);
        expect(provider.items.first.id, 4);
        expect(provider.items.first.isRead, isTrue);
        expect(provider.unreadCount, 2);
      },
    );

    test('belum login → rute notifikasi diabaikan', () async {
      await connectAuth(loggedIn: false);

      push.tapNotification('/medication');
      await pumpEventQueue();

      expect(provider.pendingRoute, isNull);
    });

    test(
      'aplikasi dibuka dari notifikasi (tertutup) → rutenya dibuka',
      () async {
        push.launchMessage = const PushMessage(
          route: '/medication',
          notificationId: 1,
        );

        await connectAuth();

        expect(provider.pendingRoute, '/medication');
        expect(repo.markedRead, [1]);
        expect(provider.unreadCount, 1, reason: 'badge sudah memperhitungkan');
        expect(await push.takeLaunchMessage(), isNull, reason: 'sekali pakai');
      },
    );
  });

  group('Kotak Notifikasi', () {
    test('login → halaman pertama & jumlah belum dibaca dimuat', () async {
      await connectAuth();

      expect(provider.state, LoadState.ready);
      expect(provider.items.map((n) => n.id), [3, 2, 1]);
      expect(provider.unreadCount, 2);
      expect(provider.hasMore, isFalse);
    });

    test(
      'pesan masuk saat aplikasi terbuka → kotak & badge diperbarui',
      () async {
        await connectAuth();
        repo.items = [testNotification(id: 4), ...repo.items];

        push.emitForeground(const PushMessage(title: 'Budi mencolekmu'));
        await pumpEventQueue();

        expect(provider.items.first.id, 4);
        expect(provider.unreadCount, 3);
      },
    );

    test('gulir ke bawah → halaman berikutnya dimuat', () async {
      repo
        ..pageSize = 2
        ..items = [for (var id = 5; id >= 1; id--) testNotification(id: id)];
      await connectAuth();
      expect(provider.items.map((n) => n.id), [5, 4]);
      expect(provider.hasMore, isTrue);

      await provider.loadMore();
      await provider.loadMore();

      expect(provider.items.map((n) => n.id), [5, 4, 3, 2, 1]);
      expect(provider.hasMore, isFalse);
      expect(repo.fetchedBefore, [null, 4, 2]);
    });

    test('ketuk notifikasi → langsung ditandai dibaca', () async {
      await connectAuth();

      await provider.markRead(provider.items.first);

      expect(provider.items.first.isRead, isTrue);
      expect(provider.unreadCount, 1);
      expect(repo.markedRead, [3]);

      // Sudah dibaca → tidak memanggil server lagi.
      await provider.markRead(provider.items.first);
      expect(repo.markedRead, [3]);
    });

    test('tandai semua dibaca; jika gagal, tampilan dikembalikan', () async {
      await connectAuth();
      repo.writeError = const ApiException('Server sedang sibuk.');

      expect(await provider.markAllRead(), isFalse);
      expect(provider.unreadCount, 2);
      expect(provider.items.where((n) => !n.isRead), hasLength(2));
      expect(provider.errorMessage, 'Server sedang sibuk.');

      repo.writeError = null;
      provider.clearError();
      expect(await provider.markAllRead(), isTrue);
      expect(provider.unreadCount, 0);
      expect(provider.items.every((n) => n.isRead), isTrue);
      expect(repo.markAllCalls, 1);
    });

    test(
      'geser hapus → bisa diurungkan; dimuat ulang tetap tersembunyi',
      () async {
        await connectAuth();
        final unread = provider.items.first;

        provider.hide(unread);
        expect(provider.items.map((n) => n.id), [2, 1]);
        expect(provider.unreadCount, 1);

        await provider.refresh();
        expect(provider.items.map((n) => n.id), [2, 1]);
        expect(provider.unreadCount, 1);

        provider.undoHide(unread);
        expect(provider.items.map((n) => n.id), [3, 2, 1]);
        expect(provider.unreadCount, 2);
        expect(repo.deleted, isEmpty);

        provider.hide(unread);
        expect(await provider.delete(unread), isTrue);
        expect(repo.deleted, [3]);
        provider.undoHide(unread);
        expect(provider.items.map((n) => n.id), [
          2,
          1,
        ], reason: 'sudah terhapus');
      },
    );

    test('hapus notifikasi; jika gagal, item kembali ke tempatnya', () async {
      await connectAuth();
      final middle = provider.items[1];
      final unread = provider.items.first;

      repo.writeError = const ApiException('Server sedang sibuk.');
      expect(await provider.delete(unread), isFalse);
      expect(provider.items.map((n) => n.id), [3, 2, 1]);
      expect(provider.unreadCount, 2);

      repo.writeError = null;
      expect(await provider.delete(middle), isTrue);
      expect(await provider.delete(unread), isTrue);
      expect(provider.items.map((n) => n.id), [1]);
      expect(provider.unreadCount, 1);
      expect(repo.deleted, [2, 3]);
    });
  });
}
