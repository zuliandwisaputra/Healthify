import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';

/// Komponen dasar desain "Daun" (Opsi E): halaman krem, header hijau
/// melengkung dengan hiasan daun, kartu putih ber-border.

/// Kerangka layar: latar krem + isi. Bila [headerStatusBar] true (layar tab
/// dengan [LeafHeader]), area status bar tetap hijau saat isi digulir agar
/// ikon status bar yang putih tetap terbaca.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.bottom,
    this.headerStatusBar = false,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;

  /// Panel tetap di bawah (mis. tombol Simpan di formulir).
  final Widget? bottom;
  final bool headerStatusBar;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottom,
      body: !headerStatusBar
          ? body
          : Stack(
              children: [
                Positioned.fill(child: body),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: topInset,
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiOverlayStyle.light,
                    child: ColoredBox(color: p.header.first),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Padding standar isi layar: memperhitungkan status bar (tanpa AppBar)
/// dan tab bar melayang di bawah.
EdgeInsets pagePadding(
  BuildContext context, {
  bool hasAppBar = false,
  double top = 8,
}) {
  final insets = MediaQuery.paddingOf(context);
  return EdgeInsets.fromLTRB(
    16,
    (hasAppBar ? 0 : insets.top) + top,
    16,
    insets.bottom + 28,
  );
}

/// Padding bawah untuk isi di bawah [LeafHeader].
EdgeInsets bodyPadding(BuildContext context) =>
    EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.paddingOf(context).bottom + 28);

/// Header hijau hutan melengkung di bawah, dengan bentuk daun samar.
/// [overlap]: ruang ekstra di bawah untuk kartu yang "menumpang" header
/// (geser kartu itu ke atas dengan [OverlapUp]).
class LeafHeader extends StatelessWidget {
  const LeafHeader({
    super.key,
    required this.child,
    this.overlap = 0,
    this.leafOnLeft = false,
  });

  final Widget child;
  final double overlap;

  /// Posisi daun besar: kanan atas (default) atau kiri atas.
  final bool leafOnLeft;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ClipRSuperellipse(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: p.header,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -30,
                right: leafOnLeft ? null : -70,
                left: leafOnLeft ? -70 : null,
                child: Leaf(size: 220, angle: leafOnLeft ? 30 : -20),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, top + 10, 20, 30 + overlap),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: p.onHeader),
                  child: IconTheme.merge(
                    data: IconThemeData(color: p.onHeader),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menggeser isi ke atas agar kartu pertama menumpang header.
class OverlapUp extends StatelessWidget {
  const OverlapUp({super.key, required this.by, required this.child});

  final double by;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Transform.translate(offset: Offset(0, -by), child: child);
}

/// Bentuk daun (dua sudut membulat berlawanan), lime samar.
class Leaf extends StatelessWidget {
  const Leaf({
    super.key,
    required this.size,
    this.angle = 0,
    this.color = const Color(0x29A3E635),
  });

  final double size;
  final double angle;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Transform.rotate(
      angle: angle * math.pi / 180,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.only(
            topRight: Radius.circular(size * 0.8),
            bottomLeft: Radius.circular(size * 0.8),
          ),
        ),
      ),
    ),
  );
}

/// Baris atas di header: [leading] (avatar), teks kecil + judul, aksi.
class HeaderBar extends StatelessWidget {
  const HeaderBar({
    super.key,
    required this.title,
    this.eyebrow,
    this.leading,
    this.actions = const [],
  });

  final String title;
  final String? eyebrow;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null)
                Text(
                  eyebrow!,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: p.onHeader2,
                  ),
                ),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: p.onHeader,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final action in actions) ...[const SizedBox(width: 8), action],
      ],
    );
  }
}

/// Tombol kotak membulat transparan di header hijau (46 dp + area sentuh 48).
class HeaderButton extends StatelessWidget {
  const HeaderButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.badge = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Titik kecil di pojok ikon.
  final bool badge;

  /// Angka di pojok ikon (mis. notifikasi belum dibaca); 0 = disembunyikan.
  /// Sebutkan juga angkanya di [tooltip] untuk pembaca layar.
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: 48,
          child: Material(
            color: Colors.white.withValues(alpha: 0.12),
            shape: shape,
            child: InkWell(
              customBorder: shape,
              onTap: onPressed,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    icon,
                    size: 24,
                    color: p.onHeader.withValues(
                      alpha: onPressed == null ? 0.7 : 1,
                    ),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      top: 3,
                      right: 2,
                      child: _CountBadge(count: badgeCount),
                    )
                  else if (badge)
                    Positioned(
                      top: 11,
                      right: 12,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF43F5E),
                          shape: BoxShape.circle,
                          border: Border.all(color: p.forest, width: 2),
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

/// Pill angka lime di atas header hijau (kontras tinggi, bukan merah di hijau).
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: ShapeDecoration(
          color: p.lime,
          shape: StadiumBorder(side: BorderSide(color: p.forest, width: 2)),
        ),
        alignment: Alignment.center,
        child: Text(
          count > 99 ? '99+' : '$count',
          style: TextStyle(
            color: p.onLime,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// Kartu putih ber-border, sudut 24 (superellipse).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = AppTheme.radius,
    this.borderRadius,
    this.onTap,
    this.color,
    this.borderColor,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Sudut per sisi; jika null memakai [radius].
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  /// Warna kartu khusus (mis. biru muda untuk kartu air).
  final Color? color;
  final Color? borderColor;

  /// Bayangan hijau lembut untuk kartu yang menonjol (mis. obat berikutnya).
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: borderRadius ?? BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? p.separator),
    );
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = InkWell(onTap: onTap, customBorder: shape, child: content);
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        shadows: elevated
            ? [
                BoxShadow(
                  color: p.shadow,
                  blurRadius: 28,
                  spreadRadius: -16,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: Material(
        color: color ?? p.card,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}

/// Judul bagian (mis. "Aktivitas") dengan aksi opsional di kanan.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 0, 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Label kategori berwarna (ikon + teks), mis. "Langkah" oranye.
class CategoryLabel extends StatelessWidget {
  const CategoryLabel({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
        ),
      ),
    ],
  );
}

/// Ikon dalam kotak membulat berlatar warna lembut (gaya mockup Opsi E).
class TintIcon extends StatelessWidget {
  const TintIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.background,
  });

  final IconData icon;
  final Color color;
  final double size;

  /// Latar kotak; default warna ikon yang dipudarkan.
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: ShapeDecoration(
      color: background ?? AppPalette.of(context).tint(color),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
    ),
    child: Icon(icon, size: size * 0.55, color: color),
  );
}

/// Kelompok baris dalam satu kartu dengan garis pemisah tipis.
class CardList extends StatelessWidget {
  const CardList({super.key, required this.children, this.indent = 72});

  final List<Widget> children;

  /// Jarak kiri garis pemisah (sejajar teks, bukan ikon).
  final double indent;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Divider(height: 1, indent: indent),
          children[i],
        ],
      ],
    ),
  );
}

/// Baris daftar: ikon, judul, subjudul, nilai, chevron.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.chevron = true,
    this.titleColor,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: titleColor,
                      ),
                    ),
                    if (subtitle != null)
                      Text(subtitle!, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Text(
                  value!,
                  style: theme.textTheme.titleMedium?.copyWith(color: p.label2),
                ),
              ],
              ?trailing,
              if (onTap != null && chevron)
                Icon(Icons.chevron_right_rounded, color: p.label3),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bar progres tipis berujung bulat (pengganti LinearProgressIndicator).
class SoftBar extends StatelessWidget {
  const SoftBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.trackColor,
  });

  final double value;
  final Color color;
  final double height;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: trackColor ?? AppPalette.of(context).track,
          child: Align(
            alignment: Alignment.centerLeft,
            // Skill flutter-animations: animasi implisit, dilewati saat
            // "kurangi animasi" aktif.
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value.clamp(0, 1).toDouble()),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(height / 2),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
