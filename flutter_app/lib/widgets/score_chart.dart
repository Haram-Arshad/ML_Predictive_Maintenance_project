import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/reading.dart';
import 'format.dart';

/// Axis step as 1, 2 or 5 x 10^n so labels never repeat or wrap.
double _niceInterval(double maxValue) {
  final raw = maxValue / 5;
  final exponent = pow(10, (log(raw) / ln10).floor()).toDouble();
  final fraction = raw / exponent;
  final nice =
      fraction <= 1 ? 1 : (fraction <= 2 ? 2 : (fraction <= 5 ? 5 : 10));
  return nice * exponent;
}

/// Smooth line chart with a soft fill, a labelled dashed red limit line
/// and a tooltip that shows the value and its replay time.
class ScoreChart extends StatelessWidget {
  const ScoreChart({
    super.key,
    required this.readings,
    required this.threshold,
    required this.color,
  });

  final List<Reading> readings;
  final double? threshold;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final grid =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08);
    const limitRed = Color(0xFFEF4444);

    final spots = [
      for (var i = 0; i < readings.length; i++)
        FlSpot(i.toDouble(), readings[i].score),
    ];

    var maxValue = threshold ?? 0.0;
    for (final r in readings) {
      if (r.score > maxValue) maxValue = r.score;
    }
    if (maxValue <= 0) maxValue = 1;

    final interval = _niceInterval(maxValue * 1.1);
    final maxY = ((maxValue * 1.1) / interval).ceil() * interval;
    final maxX = readings.length > 1 ? (readings.length - 1).toDouble() : 1.0;

    return Padding(
      padding: const EdgeInsets.only(top: 8, right: 8),
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: maxX,
          minY: 0,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: grid, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                interval: interval,
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (touchedSpots) => touchedSpots.map((s) {
                final i = s.x.round().clamp(0, readings.length - 1).toInt();
                return LineTooltipItem(
                  s.y.toStringAsFixed(4),
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  children: [
                    TextSpan(
                      text: '\n${formatShortTime(readings[i].dataTime)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              if (threshold != null)
                HorizontalLine(
                  y: threshold!,
                  color: limitRed,
                  strokeWidth: 2,
                  dashArray: [6, 4],
                  label: HorizontalLineLabel(
                    show: true,
                    alignment: Alignment.topRight,
                    padding: const EdgeInsets.only(right: 4, bottom: 2),
                    style: const TextStyle(
                      color: limitRed,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                    labelResolver: (_) =>
                        'limit ${threshold!.toStringAsFixed(5)}',
                  ),
                ),
            ],
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              preventCurveOverShooting: true,
              barWidth: 3,
              color: color,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.25),
                    color.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}