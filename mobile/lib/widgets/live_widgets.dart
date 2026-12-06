import 'package:flutter/material.dart';

import '../app/theme.dart';

/// WebSocket: penanda "Live" di layar realtime (S7 Feed, S9 Leaderboard,
/// S12 Pantau Pendamping). Hanya tampil saat koneksi Reverb tersambung; jika
/// terputus, layar tetap bisa diperbarui dengan tarik-untuk-segarkan.
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key, required this.live});

  final bool live;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: live ? const _LivePill() : const SizedBox.shrink(),
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      // Kalimat utuh untuk TalkBack, bukan sekadar "Live"; node sendiri agar
      // tidak tergabung dengan judul bagian di sebelahnya.
      container: true,
      label: 'Pembaruan langsung aktif',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: ShapeDecoration(
          color: p.selectedPill,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PulseDot(color: p.onSelectedPill),
            const SizedBox(width: 6),
            Text(
              'Live',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: p.onSelectedPill,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Titik yang berdenyut pelan; diam jika "kurangi animasi" aktif.
class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 1;
    } else if (!_started) {
      // Berdenyut beberapa kali saat baru tersambung, lalu diam (hemat baterai).
      // Jumlah ganjil agar berhenti dalam keadaan terang penuh.
      _started = true;
      _controller.repeat(reverse: true, count: 5);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _controller.drive(
      Tween<double>(
        begin: 0.35,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeInOut)),
    ),
    child: Container(
      width: 8,
      height: 8,
      decoration: ShapeDecoration(
        color: widget.color,
        shape: const CircleBorder(),
      ),
    ),
  );
}

/// Sorotan singkat untuk data yang baru berubah lewat WebSocket: latar hijau
/// muda yang memudar (dan masuk perlahan untuk item feed baru). Dipicu saat
/// [trigger] bukan null dan berubah. Tanpa animasi jika "kurangi animasi" aktif.
class LiveHighlight extends StatefulWidget {
  const LiveHighlight({
    super.key,
    required this.trigger,
    required this.child,
    this.enter = false,
  });

  /// Nilai baru (mis. nomor pembaruan leaderboard) → sorot sekali lagi.
  final Object? trigger;

  /// Item baru: muncul perlahan dari atas (feed).
  final bool enter;
  final Widget child;

  @override
  State<LiveHighlight> createState() => _LiveHighlightState();
}

class _LiveHighlightState extends State<LiveHighlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    value: 1,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.trigger != null) _play();
  }

  @override
  void didUpdateWidget(LiveHighlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != null && widget.trigger != oldWidget.trigger) _play();
  }

  void _play() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final glow = p.selectedPill;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        // 0 → 1: sorotan memudar (easeOutCubic), item baru masuk di 300 ms awal.
        final fade = Curves.easeOutCubic.transform(t);
        final entering = widget.enter
            ? Curves.easeOutCubic.transform((t * 1600 / 300).clamp(0, 1))
            : 1.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: t >= 1 ? null : glow.withValues(alpha: (1 - fade) * 0.9),
          ),
          child: Opacity(
            opacity: entering,
            child: Transform.translate(
              offset: Offset(0, (1 - entering) * -8),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
