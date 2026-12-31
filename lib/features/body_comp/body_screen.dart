import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../core/db/app_database.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';
import 'body_log_sheet.dart';

class BodyScreen extends ConsumerStatefulWidget {
  const BodyScreen({super.key});

  @override
  ConsumerState<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends ConsumerState<BodyScreen> {
  int _tab = 0; // 0 = Measurements, 1 = Charts
  int _rangeDays = 30; // 7, 30, 90, 365, 0 (All)

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Body'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(
              LucideIcons.settings,
              size: 20,
              color: AppColors.inkSecondary,
            ),
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showBodyLogSheet(context, ref),
        icon: const Icon(LucideIcons.plus, size: 18),
        label: const Text('Log entry'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: QuietSegmentedControl<int>(
              items: const [
                (value: 0, label: 'Measurements', icon: null),
                (value: 1, label: 'Charts', icon: null),
              ],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
          ),
          Expanded(
            child: _tab == 0 ? _buildMeasurements() : _buildCharts(),
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurements() {
    final async = ref.watch(bodyCompLogsProvider);
    return async.when(
      data: (logs) {
        if (logs.isEmpty) {
          return EmptyState(
            icon: LucideIcons.scale,
            title: 'No body measurements',
            subtitle:
                'Track weight, BMI, body composition, reports, and progress photos',
            action: FilledButton.icon(
              onPressed: () => showBodyLogSheet(context, ref),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Log first entry'),
            ),
          );
        }
        final latest = logs.first;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            MinimalCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionLabel(
                    'Latest snapshot',
                    trailing: PillBadge(
                      label:
                          'BMI ${latest.bmi.toStringAsFixed(1)} · ${bmiCategory(latest.bmi)}',
                      color: AppColors.inkSecondary,
                      background: AppColors.surfaceRaised,
                      mono: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        formatNumber(latest.weightKg),
                        style: monoStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w500,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'kg',
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 24,
                    runSpacing: 12,
                    children: [
                      _MetricStat(
                        'Height',
                        '${formatNumber(latest.heightCm)} cm',
                      ),
                      if (latest.bodyFatPct != null)
                        _MetricStat(
                          'Body fat',
                          '${formatNumber(latest.bodyFatPct!)}%',
                        ),
                      if (latest.skeletalMuscleKg != null)
                        _MetricStat(
                          'Muscle',
                          '${formatNumber(latest.skeletalMuscleKg!)} kg',
                        ),
                      if (latest.visceralFatLevel != null)
                        _MetricStat(
                          'Visceral fat',
                          formatNumber(latest.visceralFatLevel!),
                        ),
                      if (latest.bmrKcal != null)
                        _MetricStat(
                          'BMR',
                          '${formatNumber(latest.bmrKcal!, decimals: 0)} kcal',
                        ),
                      if (latest.bodyWaterPct != null)
                        _MetricStat(
                          'Body water',
                          '${formatNumber(latest.bodyWaterPct!)}%',
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const SectionLabel('History'),
            const SizedBox(height: 8),
            ...logs.map(
              (log) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _BodyLogCard(log: log),
              ),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildCharts() {
    final allBody = ref.watch(bodyCompLogsProvider).asData?.value ?? [];
    final allFood = ref.watch(allFoodLogsProvider).asData?.value ?? [];
    final allWorkouts = ref.watch(allWorkoutsDetailProvider).asData?.value ?? [];
    final goal = ref.watch(activeGoalTodayProvider).asData?.value;

    final cutoff = _rangeDays == 0
        ? DateTime(2000)
        : DateTime.now().subtract(Duration(days: _rangeDays));
    final cutoffKey = toDateKey(cutoff);

    final bodyFiltered = allBody
        .where((b) => b.dateKey.compareTo(cutoffKey) >= 0)
        .toList()
        .reversed
        .toList();

    final bodyFatPoints =
        bodyFiltered.where((b) => b.bodyFatPct != null).toList();

    final calByDay = <String, double>{};
    for (final f in allFood) {
      if (f.status != 'confirmed') continue;
      if (f.dateKey.compareTo(cutoffKey) < 0) continue;
      calByDay[f.dateKey] = (calByDay[f.dateKey] ?? 0) + f.caloriesKcal;
    }
    final calKeys = calByDay.keys.toList()..sort();

    final volByDay = <String, double>{};
    for (final w in allWorkouts) {
      if (w.session.status != 'confirmed') continue;
      if (w.session.dateKey.compareTo(cutoffKey) < 0) continue;
      volByDay[w.session.dateKey] =
          (volByDay[w.session.dateKey] ?? 0) + w.totalVolume;
    }
    final volKeys = volByDay.keys.toList()..sort();
    final calGoal = goal?.caloriesKcal ?? 2200;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        QuietSegmentedControl<int>(
          items: const [
            (value: 7, label: '7D', icon: null),
            (value: 30, label: '30D', icon: null),
            (value: 90, label: '90D', icon: null),
            (value: 365, label: '1Y', icon: null),
            (value: 0, label: 'All', icon: null),
          ],
          value: _rangeDays,
          onChanged: (v) => setState(() => _rangeDays = v),
        ),
        const SizedBox(height: 16),

        // Primary chart — taller and richer hierarchy
        _ChartCard(
          title: 'Weight trend',
          subtitle: bodyFiltered.isNotEmpty
              ? 'Latest ${formatNumber(bodyFiltered.last.weightKg)} kg'
              : null,
          height: 220,
          child: bodyFiltered.length < 2
              ? const _ChartEmpty('Log at least 2 weight entries to plot')
              : LineChart(
                  _trendLineData(
                    dates: bodyFiltered.map((b) => b.dateKey).toList(),
                    values: bodyFiltered.map((b) => b.weightKg).toList(),
                    color: AppColors.ink,
                    unit: ' kg',
                    showArea: true,
                  ),
                ),
        ),
        const SizedBox(height: 12),

        _ChartCard(
          title: 'Body fat %',
          subtitle: bodyFatPoints.isNotEmpty
              ? 'Latest ${formatNumber(bodyFatPoints.last.bodyFatPct!)}%'
              : null,
          height: 168,
          child: bodyFatPoints.length < 2
              ? const _ChartEmpty('Log at least 2 body fat entries to plot')
              : LineChart(
                  _trendLineData(
                    dates: bodyFatPoints.map((b) => b.dateKey).toList(),
                    values: bodyFatPoints.map((b) => b.bodyFatPct!).toList(),
                    color: AppColors.protein,
                    unit: '%',
                    showArea: false,
                  ),
                ),
        ),
        const SizedBox(height: 12),

        _ChartCard(
          title: 'Daily calories',
          subtitle: 'Goal ${formatNumber(calGoal, decimals: 0)} kcal',
          height: 168,
          child: calKeys.isEmpty
              ? const _ChartEmpty('No meals logged in this period')
              : BarChart(
                  BarChartData(
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => const FlLine(
                        color: AppColors.divider,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    extraLinesData: ExtraLinesData(
                      horizontalLines: [
                        HorizontalLine(
                          y: calGoal,
                          color: AppColors.inkMuted.withValues(alpha: 0.5),
                          strokeWidth: 1,
                          dashArray: [4, 4],
                        ),
                      ],
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => AppColors.ink,
                        getTooltipItem: (group, _, rod, _) {
                          final key = calKeys[group.x];
                          final label =
                              DateFormat('MMM d').format(dateFromKey(key));
                          return BarTooltipItem(
                            '${formatNumber(rod.toY, decimals: 0)} kcal\n$label',
                            monoStyle(
                              fontSize: 11,
                              color: AppColors.surface,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: _axisTitles(
                      dates: calKeys,
                      yDecimals: 0,
                      reservedLeft: 42,
                    ),
                    barGroups: calKeys.asMap().entries.map((e) {
                      final val = calByDay[e.value] ?? 0;
                      return BarChartGroupData(
                        x: e.key,
                        barRods: [
                          BarChartRodData(
                            toY: val,
                            width: calKeys.length > 20 ? 6 : 10,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(3),
                            ),
                            color: val > calGoal * 1.05
                                ? AppColors.danger
                                : AppColors.ink,
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
        ),
        const SizedBox(height: 12),

        _ChartCard(
          title: 'Workout volume',
          subtitle: 'kg per session',
          height: 168,
          child: volKeys.isEmpty
              ? const _ChartEmpty('No workouts logged in this period')
              : BarChart(
                  BarChartData(
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => const FlLine(
                        color: AppColors.divider,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => AppColors.ink,
                        getTooltipItem: (group, _, rod, _) {
                          final key = volKeys[group.x];
                          final label =
                              DateFormat('MMM d').format(dateFromKey(key));
                          return BarTooltipItem(
                            '${formatVolume(rod.toY)}\n$label',
                            monoStyle(
                              fontSize: 11,
                              color: AppColors.surface,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: _axisTitles(
                      dates: volKeys,
                      yDecimals: 0,
                      reservedLeft: 44,
                    ),
                    barGroups: volKeys.asMap().entries.map((e) {
                      return BarChartGroupData(
                        x: e.key,
                        barRods: [
                          BarChartRodData(
                            toY: volByDay[e.value] ?? 0,
                            width: volKeys.length > 20 ? 6 : 10,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(3),
                            ),
                            color: AppColors.success,
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
        ),
      ],
    );
  }

  FlTitlesData _axisTitles({
    required List<String> dates,
    int yDecimals = 1,
    double reservedLeft = 40,
  }) {
    final interval = (dates.length / 4).ceilToDouble().clamp(1.0, 999.0);
    return FlTitlesData(
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: reservedLeft,
          getTitlesWidget: (v, _) => Text(
            formatNumber(v, decimals: yDecimals),
            style: monoStyle(
              fontSize: 10,
              fontWeight: FontWeight.w400,
              color: AppColors.inkMuted,
            ),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 24,
          interval: interval,
          getTitlesWidget: (v, _) {
            final idx = v.round();
            if (idx < 0 || idx >= dates.length) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                DateFormat('MMM d').format(dateFromKey(dates[idx])),
                style: monoStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                  color: AppColors.inkMuted,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  LineChartData _trendLineData({
    required List<String> dates,
    required List<double> values,
    required Color color,
    required String unit,
    required bool showArea,
  }) {
    final spots = values
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value))
        .toList();
    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) => const FlLine(
          color: AppColors.divider,
          strokeWidth: 1,
        ),
      ),
      borderData: FlBorderData(show: false),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => AppColors.ink,
          getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
            final label =
                DateFormat('MMM d').format(dateFromKey(dates[spot.spotIndex]));
            return LineTooltipItem(
              '${formatNumber(spot.y)}$unit\n$label',
              monoStyle(fontSize: 11, color: AppColors.surface),
            );
          }).toList(),
        ),
      ),
      titlesData: _axisTitles(dates: dates),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 2,
          dotData: FlDotData(
            show: spots.length <= 16,
            getDotPainter: (_, _, _, _) => FlDotCirclePainter(
              radius: 2.5,
              color: color,
              strokeWidth: 0,
            ),
          ),
          belowBarData: BarAreaData(
            show: showArea,
            color: color.withValues(alpha: 0.05),
          ),
        ),
      ],
    );
  }
}

class _BodyLogCard extends ConsumerWidget {
  const _BodyLogCard({required this.log});

  final BodyCompLog log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MinimalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatNumber(log.weightKg)} kg · BMI ${log.bmi.toStringAsFixed(1)}',
                      style: monoStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatDisplayDate(dateFromKey(log.dateKey))} · ${log.source.replaceAll('_', ' ')}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
                onPressed: () =>
                    ref.read(databaseProvider).deleteBodyCompLog(log.id),
              ),
            ],
          ),
          if (log.bodyFatPct != null ||
              log.skeletalMuscleKg != null ||
              log.visceralFatLevel != null ||
              log.bmrKcal != null ||
              log.bodyWaterPct != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (log.bodyFatPct != null)
                  Text(
                    'BF ${formatNumber(log.bodyFatPct!)}%',
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                if (log.skeletalMuscleKg != null)
                  Text(
                    'Muscle ${formatNumber(log.skeletalMuscleKg!)} kg',
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                if (log.visceralFatLevel != null)
                  Text(
                    'Visceral ${formatNumber(log.visceralFatLevel!)}',
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                if (log.bmrKcal != null)
                  Text(
                    'BMR ${formatNumber(log.bmrKcal!, decimals: 0)}',
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                if (log.bodyWaterPct != null)
                  Text(
                    'Water ${formatNumber(log.bodyWaterPct!)}%',
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkSecondary,
                    ),
                  ),
              ],
            ),
          ],
          if (log.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              log.notes,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.inkSecondary,
                height: 1.4,
              ),
            ),
          ],
          FutureBuilder<List<BodyAttachment>>(
            future: ref.read(databaseProvider).getAttachmentsForLog(log.id),
            builder: (ctx, snap) {
              final attachments = snap.data ?? const [];
              if (attachments.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  height: 68,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: attachments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (c, i) {
                      final att = attachments[i];
                      return FutureBuilder<File>(
                        future: ref
                            .read(backupServiceProvider)
                            .resolveAttachmentFile(att.fileName),
                        builder: (fc, fileSnap) {
                          final file = fileSnap.data;
                          if (file == null || !file.existsSync()) {
                            return Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceRaised,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.control),
                              ),
                              child: const Icon(
                                LucideIcons.imageOff,
                                size: 18,
                                color: AppColors.inkMuted,
                              ),
                            );
                          }
                          return GestureDetector(
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (dCtx) => Dialog(
                                backgroundColor: Colors.black,
                                insetPadding: const EdgeInsets.all(12),
                                child: Stack(
                                  children: [
                                    InteractiveViewer(
                                      child: Image.file(file),
                                    ),
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: IconButton(
                                        icon: const Icon(
                                          LucideIcons.x,
                                          color: Colors.white,
                                        ),
                                        onPressed: () => Navigator.pop(dCtx),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.control),
                              child: Image.file(
                                file,
                                width: 68,
                                height: 68,
                                fit: BoxFit.cover,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MetricStat extends StatelessWidget {
  const _MetricStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: monoStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    this.subtitle,
    required this.height,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MinimalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                  ),
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: monoStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: AppColors.inkMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(height: height, child: child),
        ],
      ),
    );
  }
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
      ),
    );
  }
}
