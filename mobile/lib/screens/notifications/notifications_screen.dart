import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/date_utils.dart';
import '../../core/load_state.dart';
import '../../models/app_notification.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface.dart';

/// Path layar ini (notifikasi uji membuka Kotak Notifikasi sendiri).
const _inboxPath = '/home/notifications';

/// Ikon & warna per jenis notifikasi (ikon + teks, bukan warna saja).
(IconData, Color) notificationVisual(
  NotificationKind kind,
  AppPalette p,
) => switch (kind) {
  NotificationKind.medicationReminder => (Icons.medication_rounded, p.med),
  NotificationKind.medicationMissed => (Icons.assignment_late_rounded, p.mood),
  NotificationKind.waterReminder => (Icons.water_drop_rounded, p.water),
  NotificationKind.nudge => (Icons.waving_hand_rounded, p.steps),
  NotificationKind.challengeOvertaken => (Icons.emoji_events_rounded, p.sleep),
  NotificationKind.memberJoined => (Icons.person_add_alt_1_rounded, p.green),
  NotificationKind.challengeCreated => (Icons.flag_rounded, p.sleep),
  NotificationKind.test ||
  NotificationKind.other => (Icons.notifications_rounded, p.green),
};

/// S15 Kotak Notifikasi: riwayat push notification (PRD bagian 8).
/// Ketuk = tandai dibaca + buka layar terkait; geser = hapus (bisa diurungkan).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // CRUD Read: muat ulang saat layar dibuka (badge mungkin sudah usang).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notifications = context.read<NotificationProvider>();
      notifications.items.isEmpty
          ? notifications.load()
          : notifications.refresh();
    });
  }

  /// Ketuk: tandai dibaca (CRUD Update), lalu buka layar tujuannya.
  void _open(AppNotification notification) {
    context.read<NotificationProvider>().markRead(notification);
    final route = notification.route;
    if (route != null && route != _inboxPath) context.go(route);
  }

  /// Geser: hilang dari daftar sekarang, dihapus di server (CRUD Delete)
  /// setelah SnackBar "Urungkan" lewat.
  void _delete(AppNotification notification) {
    final notifications = context.read<NotificationProvider>();
    final messenger = ScaffoldMessenger.of(context);
    notifications.hide(notification);
    // SnackBar sebelumnya ditutup → hapusnya langsung dikirim ke server.
    messenger.hideCurrentSnackBar();
    messenger
        .showSnackBar(
          SnackBar(
            content: Text('"${notification.title}" dihapus.'),
            action: SnackBarAction(label: 'Urungkan', onPressed: () {}),
            // SnackBar beraksi bawaannya menetap; di sini harus hilang
            // sendiri agar hapusnya benar-benar dikirim ke server.
            persist: false,
            duration: const Duration(seconds: 5),
          ),
        )
        .closed
        .then((reason) async {
          if (reason == SnackBarClosedReason.action) {
            notifications.undoHide(notification);
            return;
          }
          final deleted = await notifications.delete(notification);
          if (!deleted) {
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  notifications.errorMessage ?? 'Gagal menghapus notifikasi.',
                ),
              ),
            );
          }
        });
  }

  Future<void> _markAllRead() async {
    final notifications = context.read<NotificationProvider>();
    final ok = await notifications.markAllRead();
    if (!mounted) return;
    showMessage(
      context,
      ok
          ? 'Semua notifikasi ditandai dibaca.'
          : notifications.errorMessage ?? 'Gagal menandai notifikasi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Provider: daftar & badge ikut berubah saat notifikasi baru masuk.
    final notifications = context.watch<NotificationProvider>();
    final items = notifications.items;

    return AppPage(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: switch (notifications.state) {
        LoadState.error when items.isEmpty => ErrorView(
          message: notifications.errorMessage ?? 'Terjadi kesalahan.',
          onRetry: notifications.load,
        ),
        LoadState.idle || LoadState.loading when items.isEmpty =>
          const LoadingView(message: 'Memuat notifikasi…'),
        _ => RefreshIndicator(
          onRefresh: notifications.refresh,
          child: items.isEmpty
              ? const _EmptyInbox()
              : ListView(
                  padding: pagePadding(context, hasAppBar: true),
                  children: [
                    _UnreadBar(
                      unread: notifications.unreadCount,
                      onMarkAll: _markAllRead,
                    ),
                    for (final group in _groupByDay(items)) ...[
                      SectionHeader(dayLabel(group.first.createdAt)),
                      CardList(
                        children: [
                          for (final n in group)
                            _NotificationTile(
                              key: ValueKey(n.id),
                              notification: n,
                              onTap: () => _open(n),
                              onDelete: () => _delete(n),
                            ),
                        ],
                      ),
                    ],
                    if (notifications.hasMore) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: notifications.isLoadingMore
                            ? null
                            : notifications.loadMore,
                        child: Text(
                          notifications.isLoadingMore
                              ? 'Memuat…'
                              : 'Muat notifikasi sebelumnya',
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Geser notifikasi ke samping untuk menghapus. '
                      'Notifikasi lebih dari 30 hari dihapus otomatis.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
        ),
      },
    );
  }
}

/// Kelompokkan per hari (daftar sudah urut terbaru dulu dari server).
List<List<AppNotification>> _groupByDay(List<AppNotification> items) {
  final groups = <List<AppNotification>>[];
  for (final item in items) {
    if (groups.isNotEmpty &&
        isSameDay(groups.last.first.createdAt, item.createdAt)) {
      groups.last.add(item);
    } else {
      groups.add([item]);
    }
  }
  return groups;
}

/// "2 belum dibaca" + tombol "Tandai semua dibaca".
class _UnreadBar extends StatelessWidget {
  const _UnreadBar({required this.unread, required this.onMarkAll});

  final int unread;
  final VoidCallback onMarkAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            unread == 0 ? 'Semua sudah dibaca' : '$unread belum dibaca',
            style: theme.textTheme.titleSmall?.copyWith(color: p.label2),
          ),
          if (unread > 0)
            TextButton.icon(
              onPressed: onMarkAll,
              icon: const Icon(Icons.done_all_rounded),
              label: const Text('Tandai semua dibaca'),
            ),
        ],
      ),
    );
  }
}

/// Satu notifikasi: ikon jenis, judul (tebal jika baru), isi, jam, titik baru.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDelete,
  });

  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final unread = !notification.isRead;
    final (icon, color) = notificationVisual(notification.kind, p);
    final time = DateFormat.Hm('id').format(notification.createdAt);

    final deleteBackground = ColoredBox(
      color: theme.colorScheme.error,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 2; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.delete_outline_rounded,
                    color: theme.colorScheme.onError,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Hapus',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onError,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('dismiss-${notification.id}'),
      background: deleteBackground,
      onDismissed: (_) => onDelete(),
      child: Semantics(
        // Alternatif geser untuk pembaca layar (TalkBack).
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Hapus notifikasi'): onDelete,
        },
        child: Material(
          color: unread
              ? p.selectedPill.withValues(alpha: p.isDark ? 0.45 : 0.5)
              : Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TintIcon(icon: icon, color: color),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: unread
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                        if (notification.body.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            notification.body,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: p.label2,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          unread ? '$time · Baru' : time,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: unread ? p.greenText : p.label2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (unread)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 6),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: p.isDark ? p.lime : p.forest,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kotak kosong yang tetap bisa ditarik untuk menyegarkan.
class _EmptyInbox extends StatelessWidget {
  const _EmptyInbox();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      padding: pagePadding(context, hasAppBar: true),
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight * 0.7),
          child: const EmptyView(
            icon: Icons.notifications_none_rounded,
            title: 'Belum ada notifikasi',
            message:
                'Pengingat obat, minum air, dan kabar dari circle-mu '
                'akan muncul di sini.',
          ),
        ),
      ],
    ),
  );
}
