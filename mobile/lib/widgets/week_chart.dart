import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/theme.dart';
import '../core/date_utils.dart';
import '../models/daily_log.dart';
import 'surface.dart';

/// Metrik yang bisa dipilih di grafik 7 hari.
enum WeekMetric { score, steps }

/// Warna batang grafik: [strong] untuk hari ini, [muted] untuk hari lain.
/// Keduanya >= 3:1 terhadap kartu (dikunci di test/app/theme_test.dart).
({Color strong, Color muted}) weekChartColors(AppPalette p, WeekMetric m) =>
    switch (m) {
      WeekMetric.score when p.isDark => (
        strong: p.lime,
        muted: Color.alphaBlend(p.lime.withValues(alpha: 0.55), p.card),
      ),
      WeekMetric.score => (
        strong: p.forest,
        muted: Color.alphaBlend(p.forest.withValues(alpha: 0.65), p.card),
      ),
      WeekMetric.steps => (strong: p.stepsText, muted: p.steps),
    };

/// Kartu "7 hari terakhir" (PRD FR-2.3): grafik batang Skor Sehat atau
/// langkah, dipakai di Beranda dan Riwayat. Data dari
/// `HealthProvider.lastSevenDays` (hari ini memakai catatan langsung).
class WeekChartCard extends StatefulWidget {
  const WeekChartCard({
    super.key,
    required this.days,
    required this.stepGoal,
    this.historyFailed = false,
  });

  /// Tepat 7 hari, urut dari 6 hari lalu sampai hari ini.
  final List<DayStat> days;
  final int stepGoal;

  /// Riwayat gagal dimuat (mis. offline): hari lalu tampak kosong, jadi
  /// beri tahu user alih-alih mengira belum mencatat.
  final bool historyFailed;

  @override
  State<WeekChartCard> createState() => _WeekChartCardState();
}

class _WeekChartCardState extends State<WeekChartCard> {
  WeekMetric _metric = WeekMetric.score;

  /// Hari yang diketuk (tooltip tetap tampil sampai diketuk lagi).
  int? _selected;

  int? _valueOf(DayStat day) => switch (_metric) {
    WeekMetric.score => day.score,
    WeekMetric.steps => day.steps,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final values = [for (final d in widget.days) _valueOf(d)];
    final known = values.whereType<int>().toList();
    final average = known.isEmpty
        ? null
        : (known.reduce((a, b) => a + b) / known.length).round();
    final isScore = _metric == WeekMetric.score;
    final reached = known.where((v) => v >= widget.stepGoal).length;

    final caption = known.isEmpty
        ? 'Belum ada catatan dalam 7 hari ini.'
        : isScore
        ? '${known.length} dari 7 hari tercatat'
        : '$reached dari 7 hari capai target ${thousands(widget.stepGoal)}';

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Pilihan metrik di atas grafik (satu baris).
          SegmentedButton<WeekMetric>(
            segments: const [
              ButtonSegment(
                value: WeekMetric.score,
                label: Text('Skor Sehat'),
                icon: Icon(Icons.eco_rounded),
              ),
              ButtonSegment(
                value: WeekMetric.steps,
                label: Text('Langkah'),
                icon: Icon(Icons.directions_walk_rounded),
              ),
            ],
            selected: {_metric},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _metric = s.first),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                average == null ? '–' : thousands(average),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isScore ? 'rata-rata 7 hari' : 'langkah/hari rata-rata',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _WeekBars(
            days: widget.days,
            values: values,
            metric: _metric,
            stepGoal: widget.stepGoal,
            selected: _selected,
            onSelect: (i) => setState(() => _selected = i),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text(caption, style: theme.textTheme.bodySmall)),
              // Legenda garis target (label tidak ditaruh di garis agar
              // tidak menimpa batang yang melewati target).
              if (!isScore) ...[
                const SizedBox(width: 8),
                _DashSwatch(color: p.label2),
                const SizedBox(width: 6),
                Text('Target', style: theme.textTheme.bodySmall),
              ],
            ],
          ),
          if (widget.historyFailed) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.cloud_off_rounded, size: 16, color: p.label2),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Riwayat belum termuat. Tarik ke bawah untuk mencoba lagi.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          if (!isScore && known.isEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Langkah terisi otomatis dari sensor HP, atau isi manual di Catat.',
              style: theme.textTheme.bodySmall?.copyWith(color: p.label2),
            ),
          ],
        ],
      ),
    );
  }
}

/// Grafik batang fl_chart. Pembaca layar mendapat ringkasan per hari karena
/// tooltip sentuh tidak terbaca TalkBack.
class _WeekBars extends StatelessWidget {
  const _WeekBars({
    required this.days,
    required this.values,
    required this.metric,
    required this.stepGoal,
    required this.selected,
    required this.onSelect,
  });

  final List<DayStat> days;
  final List<int?> values;
  final WeekMetric metric;
  final int stepGoal;
  final int? selected;
  final ValueChanged<int?> onSelect;

  bool get _isScore => metric == WeekMetric.score;

  /// Skala sumbu Y: skor 0–100; langkah dibulatkan ke angka "rapi" dan
  /// selalu memuat garis target.
  ({double max, double interval}) _scale() {
    if (_isScore) return (max: 100, interval: 50);
    final top = math
        .max(stepGoal, values.whereType<int>().fold<int>(0, math.max))
        .toDouble();
    final raw = math.max(top, 2) / 2;
    final magnitude = math
        .pow(10, (math.log(raw) / math.ln10).floor())
        .toDouble();
    final interval = [
      1.0,
      2.0,
      2.5,
      5.0,
      10.0,
    ].map((f) => f * magnitude).firstWhere((s) => s >= raw);
    return (max: (top / interval).ceil() * interval, interval: interval);
  }

  String _valueText(int? value) => switch (value) {
    null => 'belum dicatat',
    final v when _isScore => 'skor $v',
    final v => '${thousands(v)} langkah',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final colors = weekChartColors(p, metric);
    final (:max, :interval) = _scale();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final axisStyle = theme.textTheme.labelSmall?.copyWith(color: p.label2);
    final compact = NumberFormat.compact(locale: 'id');

    final summary = [
      '${_isScore ? 'Grafik Skor Sehat' : 'Grafik langkah'} 7 hari terakhir.',
      for (var i = 0; i < days.length; i++)
        '${i == days.length - 1 ? 'Hari ini' : DateFormat.EEEE('id').format(days[i].date)}: '
            '${_valueText(values[i])}.',
      if (!_isScore) 'Target ${thousands(stepGoal)} langkah.',
    ].join(' ');

    return Semantics(
      container: true,
      label: summary,
      excludeSemantics: true,
      child: SizedBox(
        height: 168,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Batang maks. 22 px, sisanya ruang kosong antar batang.
            final slot = (constraints.maxWidth - 36) / 7;
            final barWidth = math.min(22.0, slot * 0.6);
            // Seluruh kolom hari (bukan hanya batangnya) bisa diketuk.
            final touchPad = math.max(0.0, (slot - barWidth) / 2);
            return BarChart(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              BarChartData(
                minY: 0,
                maxY: max,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: interval,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: p.separator, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      interval: interval,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        space: 6,
                        child: Text(
                          _isScore
                              ? value.round().toString()
                              : compact.format(value),
                          style: axisStyle,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        final isToday = i == days.length - 1;
                        return SideTitleWidget(
                          meta: meta,
                          space: 6,
                          child: Text(
                            DateFormat.E('id').format(days[i].date),
                            style: axisStyle?.copyWith(
                              color: isToday ? p.label : p.label2,
                              fontWeight: isToday ? FontWeight.w800 : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                // Garis target langkah (putus-putus, lihat legenda).
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (!_isScore)
                      HorizontalLine(
                        y: stepGoal.toDouble(),
                        color: p.label2,
                        strokeWidth: 1,
                        dashArray: const [4, 4],
                      ),
                  ],
                ),
                // Ketuk hari → tooltip menetap; ketuk lagi/di luar → tutup.
                barTouchData: BarTouchData(
                  handleBuiltInTouches: false,
                  allowTouchBarBackDraw: true,
                  touchExtraThreshold: EdgeInsets.symmetric(
                    horizontal: touchPad,
                  ),
                  touchCallback: (event, response) {
                    if (event is! FlTapUpEvent) return;
                    final i = response?.spot?.touchedBarGroupIndex;
                    onSelect(i == selected ? null : i);
                  },
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                    tooltipBorderRadius: BorderRadius.circular(10),
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    tooltipMargin: 8,
                    maxContentWidth: 140,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final day = days[group.x];
                      final style = theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onInverseSurface,
                      );
                      return BarTooltipItem(
                        '${dayLabel(day.date)}\n',
                        style ?? const TextStyle(),
                        children: [
                          TextSpan(
                            text: _valueText(values[group.x]),
                            style: style?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < days.length; i++)
                    BarChartGroupData(
                      x: i,
                      showingTooltipIndicators: [if (i == selected) 0],
                      barRods: [
                        BarChartRodData(
                          // Hari tanpa catatan: tunggul kecil abu-abu.
                          toY: values[i]?.toDouble() ?? max * 0.03,
                          width: barWidth,
                          color: values[i] == null
                              ? p.track
                              : i == days.length - 1
                              ? colors.strong
                              : colors.muted,
                          // Ujung data membulat 4 px, alas tetap rata.
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                          // Area sentuh setinggi grafik (tidak digambar).
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: max,
                            color: Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Contoh garis putus-putus untuk legenda "Target".
class _DashSwatch extends StatelessWidget {
  const _DashSwatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(16, 2), painter: _DashPainter(color));
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 4, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
