import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/fcm_service.dart';
import 'package:healthify/models/app_notification.dart';

void main() {
  group('AppNotification', () {
    test('membaca JSON Kotak Notifikasi dari Laravel', () {
      final page = NotificationPage.fromJson({
        'items': [
          {
            'id': 9,
            'type': 'challenge_overtaken',
            'title': 'Kamu disalip Budi Santoso!',
            'body': 'Peringkatmu turun ke #2.',
            'route': '/circle/challenge/5',
            'target_id': 5,
            'read_at': null,
            'created_at': '2026-12-05T02:00:00.000000Z',
          },
          {
            'id': 8,
            'type': 'jenis_baru_dari_server',
            'title': 'Info',
            'body': '',
            'route': null,
            'target_id': null,
            'read_at': '2026-12-05T01:00:00.000000Z',
            'created_at': '2026-12-05T00:30:00.000000Z',
          },
        ],
        'unread_count': 1,
        'next_before_id': 8,
      });

      expect(page.unreadCount, 1);
      expect(page.nextBeforeId, 8);
      final first = page.items.first;
      expect(first.kind, NotificationKind.challengeOvertaken);
      expect(first.route, '/circle/challenge/5');
      expect(first.targetId, 5);
      expect(first.isRead, isFalse);
      expect(first.createdAt.isUtc, isFalse, reason: 'jam lokal HP');
      expect(first.createdAt, DateTime.utc(2026, 12, 5, 2).toLocal());

      expect(page.items.last.kind, NotificationKind.other);
      expect(page.items.last.isRead, isTrue);
    });

    test('markedRead tidak mengubah waktu baca yang sudah ada', () {
      final readAt = DateTime(2026, 12, 5, 8);
      final notification = AppNotification(
        id: 1,
        kind: NotificationKind.nudge,
        title: 'a',
        body: 'b',
        createdAt: readAt,
      );

      final read = notification.markedRead(readAt);
      expect(read.readAt, readAt);
      expect(read.markedRead(DateTime(2027)).readAt, readAt);
    });

    test('semua jenis dari server dikenali', () {
      const server = [
        'medication_reminder',
        'medication_missed',
        'water_reminder',
        'nudge',
        'challenge_overtaken',
        'member_joined',
        'challenge_created',
        'test',
      ];
      for (final type in server) {
        expect(NotificationKind.fromApi(type).apiValue, type);
      }
    });
  });

  group('Data FCM', () {
    test('hanya rute di dalam aplikasi yang boleh dibuka', () {
      expect(appRoute('/circle/challenge/5'), '/circle/challenge/5');
      expect(appRoute('/circle?select=3'), '/circle?select=3');
      expect(appRoute('https://contoh.com'), isNull);
      expect(appRoute('//contoh.com/x'), isNull);
      expect(appRoute('medication'), isNull);
      expect(appRoute(5), isNull);
      expect(appRoute(null), isNull);
    });

    test('PushMessage membaca data FCM dari Laravel', () {
      final push = PushMessage.fromRemote(
        const RemoteMessage(
          notification: RemoteNotification(
            title: 'Waktunya minum obat pagi',
            body: 'Jadwal 07.00.',
          ),
          data: {
            'type': 'medication_reminder',
            'route': '/medication',
            'id': '',
            'notification_id': '42',
          },
        ),
      );

      expect(push.title, 'Waktunya minum obat pagi');
      expect(push.type, 'medication_reminder');
      expect(push.route, '/medication');
      expect(push.notificationId, 42);
    });

    test('payload notifikasi lokal menyimpan rute & id', () {
      const push = PushMessage(route: '/circle/7', notificationId: 9);

      final back = PushMessage.fromPayload(push.toPayload());

      expect(back.route, '/circle/7');
      expect(back.notificationId, 9);
      expect(PushMessage.fromPayload('/log').route, '/log');
      expect(PushMessage.fromPayload('{"route":"https://x.id"}').route, isNull);
      expect(PushMessage.fromPayload(null).isActionable, isFalse);
    });
  });
}
