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
import 'exercise_form_guide.dart';
import 'voice_workout_sheet.dart';
import 'workout_editor_sheet.dart';

class WorkoutsScreen extends ConsumerStatefulWidget {
  const WorkoutsScreen({super.key});

  @override
  ConsumerState<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends ConsumerState<WorkoutsScreen> {
  int _tab = 0; // 0 = History, 1 = Exercises
  String _exerciseSearch = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts'),
        actions: [
          IconButton(
            tooltip: _tab == 1 ? 'New exercise' : 'Manual workout',
            icon: const Icon(
              LucideIcons.plus,
              size: 20,
              color: AppColors.inkSecondary,
            ),
            onPressed: () {
              if (_tab == 1) {
                showCreateExerciseDialog(context, ref);
              } else {
                showWorkoutEditorSheet(
                  context,
                  ref,
                  targetDate: DateTime.now(),
                );
              }
            },
          ),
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
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              heroTag: 'voice_workout',
              onPressed: () => showVoiceWorkoutSheet(
                context,
                ref,
                targetDate: DateTime.now(),
              ),
              icon: const Icon(LucideIcons.mic, size: 18),
              label: const Text('Voice log'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: QuietSegmentedControl<int>(
              items: const [
                (value: 0, label: 'History', icon: null),
                (value: 1, label: 'Exercises', icon: null),
              ],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
          ),
          Expanded(
            child: _tab == 0 ? _buildHistory() : _buildExercises(),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory() {
    final async = ref.watch(allWorkoutsDetailProvider);
    return async.when(
      data: (sessions) {
        if (sessions.isEmpty) {
          return EmptyState(
            icon: LucideIcons.dumbbell,
            title: 'No workouts logged',
            subtitle: 'Dictate a session with voice or tap + to log manually',
            action: FilledButton.icon(
              onPressed: () => showVoiceWorkoutSheet(
                context,
                ref,
                targetDate: DateTime.now(),
              ),
              icon: const Icon(LucideIcons.mic, size: 16),
              label: const Text('Start voice log'),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          itemCount: sessions.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (ctx, i) {
            final d = sessions[i];
            final isDraft = d.session.status == 'pending_parse';
            final exerciseSummary =
                d.entries.map((e) => e.exercise.name).join(', ');
            return MinimalCard(
              color: isDraft ? AppColors.warningTint : AppColors.surface,
              borderColor: isDraft
                  ? AppColors.warning.withValues(alpha: 0.25)
                  : AppColors.border,
              onTap: () {
                if (isDraft) {
                  showVoiceWorkoutSheet(
                    context,
                    ref,
                    targetDate: dateFromKey(d.session.dateKey),
                    existingDraft: d.session,
                  );
                } else {
                  _openSessionEditor(d);
                }
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          d.session.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      if (isDraft)
                        const PillBadge(
                          label: 'Draft',
                          color: AppColors.warning,
                          background: AppColors.warningTint,
                          dotColor: AppColors.warning,
                        )
                      else if (d.totalPrs > 0)
                        PillBadge(
                          label: '${d.totalPrs} PR',
                          color: AppColors.success,
                          background: AppColors.successTint,
                          dotColor: AppColors.success,
                          mono: true,
                        ),
                      const SizedBox(width: 4),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 16,
                          color: AppColors.inkMuted,
                        ),
                        onPressed: () async {
                          await ref
                              .read(databaseProvider)
                              .deleteWorkoutSession(d.session.id);
                          await ref.read(memoryServiceProvider).syncSafely();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isDraft
                        ? 'Tap to parse · ${formatDisplayDate(dateFromKey(d.session.dateKey))}'
                        : _formatSessionSubtitle(d),
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  if (!isDraft &&
                      (d.session.workoutRating != null ||
                          d.session.caloriesRange.isNotEmpty ||
                          d.totalCalories > 0)) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (d.session.workoutRating != null)
                          PillBadge(
                            label: '${formatNumber(d.session.workoutRating!)}/10',
                            color: AppColors.inkSecondary,
                            background: AppColors.surfaceRaised,
                            mono: true,
                          ),
                        if (d.session.caloriesRange.isNotEmpty ||
                            d.totalCalories > 0)
                          PillBadge(
                            label: d.session.caloriesRange.isNotEmpty
                                ? d.session.caloriesRange
                                : '~${formatNumber(d.totalCalories, decimals: 0)} kcal',
                            color: AppColors.inkSecondary,
                            background: AppColors.surfaceRaised,
                            mono: true,
                          ),
                      ],
                    ),
                  ],
                  if (!isDraft && d.session.workoutFeedback.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      d.session.workoutFeedback,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (isDraft && d.session.rawTranscript.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      d.session.rawTranscript,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ] else if (exerciseSummary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      exerciseSummary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  String _formatSessionSubtitle(WorkoutSessionWithDetails d) {
    final parts = <String>[formatDisplayDate(dateFromKey(d.session.dateKey))];
    if (d.totalDurationSeconds > 0) {
      parts.add(formatDuration(d.totalDurationSeconds));
    }
    if (d.totalDistanceMeters > 0) {
      parts.add(formatDistance(d.totalDistanceMeters));
    }
    if (d.totalVolume > 0) {
      parts.add('${d.totalSets} sets');
      parts.add(formatVolume(d.totalVolume));
    } else if (d.entries.isNotEmpty) {
      parts.add('${d.entries.length} activities');
    }
    return parts.join(' · ');
  }

  void _openSessionEditor(WorkoutSessionWithDetails detail) {
    final editable = detail.entries
        .map(
          (e) => EditableExercise(
            name: e.exercise.name,
            exerciseId: e.exercise.id,
            exerciseType: e.exercise.exerciseType,
            notes: e.entry.notes,
            sets: e.sets
                .map(
                  (s) => EditableSet(
                    reps: s.reps,
                    weightKg: s.weightKg,
                    isWarmup: s.isWarmup,
                    durationSeconds: s.durationSeconds,
                    distanceMeters: s.distanceMeters,
                    caloriesKcal: s.caloriesKcal,
                    intensityNote: s.intensityNote,
                  ),
                )
                .toList(),
          ),
        )
        .toList();
    showWorkoutEditorSheet(
      context,
      ref,
      targetDate: dateFromKey(detail.session.dateKey),
      initialTitle: detail.session.title,
      initialExercises: editable,
      rawTranscript: detail.session.rawTranscript,
      initialNotes: detail.session.notes,
      estimatedCaloriesKcal: detail.session.estimatedCaloriesKcal,
      caloriesRange: detail.session.caloriesRange,
      workoutRating: detail.session.workoutRating,
      workoutFeedback: detail.session.workoutFeedback,
      existingSessionId: detail.session.id,
      templateId: detail.session.templateId,
    );
  }

  Widget _buildExercises() {
    final async = ref.watch(exercisesProvider);
    return async.when(
      data: (list) {
        final norm = normalizeText(_exerciseSearch);
        final filtered = list.where((e) {
          if (norm.isEmpty) return true;
          return e.normalizedName.contains(norm) ||
              e.muscleGroup.toLowerCase().contains(norm) ||
              decodeAliases(e.aliasesJson)
                  .any((a) => normalizeText(a).contains(norm));
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search exercises',
                prefixIcon: Icon(
                  LucideIcons.search,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
              ),
              onChanged: (v) => setState(() => _exerciseSearch = v),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              const EmptyState(
                icon: LucideIcons.search,
                title: 'No matching exercises',
                subtitle: 'Try another search or tap + to add one',
              )
            else
              GroupedCard(
                children: filtered.map((ex) {
                  return InkWell(
                    onTap: () => _showExerciseDetail(ex),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ex.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 14,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${ex.muscleGroup} · ${ex.equipment}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                            color: AppColors.inkMuted,
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Future<void> _showExerciseDetail(Exercise ex) async {
    final stats = await ref.read(databaseProvider).getExerciseStats(ex.id);
    if (!mounted) return;

    final isCardio = ex.exerciseType == 'cardio' ||
        (ex.muscleGroup.toLowerCase() == 'cardio') ||
        (stats.bestWeightKg == 0 &&
            (stats.bestDurationSeconds > 0 || stats.bestDistanceMeters > 0));
    final isMobility = ex.exerciseType == 'mobility' ||
        ex.muscleGroup.toLowerCase() == 'mobility';
    final isBodyweight = !isCardio &&
        !isMobility &&
        (ex.exerciseType == 'bodyweight' ||
            (stats.bestWeightKg == 0 && stats.bestReps > 0));

    final List<({String label, String value})> tiles;
    final String chartLabel;
    final double Function(ExerciseHistoryPoint p) chartValue;
    final String Function(double v) tooltipFormat;
    final List<ExerciseHistoryPoint> chartPoints;

    if (isCardio) {
      if (stats.bestDistanceMeters > 0) {
        tiles = [
          (
            label: 'Best distance',
            value: formatDistance(stats.bestDistanceMeters),
          ),
          (
            label: 'Longest time',
            value: stats.bestDurationSeconds > 0
                ? formatDuration(stats.bestDurationSeconds)
                : '—',
          ),
          (
            label: stats.totalCaloriesKcal > 0 ? 'Total kcal' : 'Sessions',
            value: stats.totalCaloriesKcal > 0
                ? '${formatNumber(stats.totalCaloriesKcal, decimals: 0)} kcal'
                : '${stats.sessionsCount}',
          ),
        ];
        chartLabel = 'Distance (m)';
        chartValue = (p) => p.distanceMeters;
        tooltipFormat = formatDistance;
        chartPoints =
            stats.history.where((p) => p.distanceMeters > 0).toList();
      } else {
        tiles = [
          (
            label: 'Longest time',
            value: stats.bestDurationSeconds > 0
                ? formatDuration(stats.bestDurationSeconds)
                : '—',
          ),
          (
            label: 'Best kcal',
            value: stats.bestCaloriesKcal > 0
                ? '${formatNumber(stats.bestCaloriesKcal, decimals: 0)} kcal'
                : '—',
          ),
          (
            label: stats.totalDurationSeconds > 0 ? 'Total time' : 'Sessions',
            value: stats.totalDurationSeconds > 0
                ? formatDuration(stats.totalDurationSeconds)
                : '${stats.sessionsCount}',
          ),
        ];
        if (stats.history.where((p) => p.durationSeconds > 0).length >= 2) {
          chartLabel = 'Duration (min)';
          chartValue = (p) => p.durationSeconds / 60.0;
          tooltipFormat = (v) => formatDuration((v * 60).round());
          chartPoints =
              stats.history.where((p) => p.durationSeconds > 0).toList();
        } else {
          chartLabel = 'Calories burned (kcal)';
          chartValue = (p) => p.caloriesKcal;
          tooltipFormat = (v) => '${formatNumber(v, decimals: 0)} kcal';
          chartPoints =
              stats.history.where((p) => p.caloriesKcal > 0).toList();
        }
      }
    } else if (isMobility) {
      tiles = [
        (label: 'Sessions', value: '${stats.sessionsCount}'),
        (
          label: 'Longest time',
          value: stats.bestDurationSeconds > 0
              ? formatDuration(stats.bestDurationSeconds)
              : '—',
        ),
        (
          label: 'Total time',
          value: stats.totalDurationSeconds > 0
              ? formatDuration(stats.totalDurationSeconds)
              : '—',
        ),
      ];
      chartLabel = 'Duration (min)';
      chartValue = (p) => p.durationSeconds / 60.0;
      tooltipFormat = (v) => formatDuration((v * 60).round());
      chartPoints = stats.history.where((p) => p.durationSeconds > 0).toList();
    } else if (isBodyweight) {
      tiles = [
        (
          label: 'Best reps',
          value: stats.bestReps > 0 ? '${stats.bestReps}' : '—',
        ),
        (
          label: 'Total reps',
          value: stats.totalReps > 0 ? '${stats.totalReps}' : '—',
        ),
        (label: 'Sessions', value: '${stats.sessionsCount}'),
      ];
      chartLabel = 'Best reps per session';
      chartValue = (p) => p.bestReps.toDouble();
      tooltipFormat = (v) => '${v.round()} reps';
      chartPoints = stats.history.where((p) => p.bestReps > 0).toList();
    } else {
      tiles = [
        (
          label: 'Best weight',
          value: stats.bestWeightKg > 0
              ? '${formatNumber(stats.bestWeightKg)} kg'
              : '—',
        ),
        (
          label: 'Est. 1RM',
          value: stats.best1Rm > 0 ? '${formatNumber(stats.best1Rm)} kg' : '—',
        ),
        (
          label: 'Best set vol',
          value: stats.bestSetVolume > 0
              ? '${formatNumber(stats.bestSetVolume, decimals: 0)} kg'
              : '—',
        ),
      ];
      chartLabel = 'Estimated 1RM (kg)';
      chartValue = (p) => p.best1Rm;
      tooltipFormat = (v) => '${formatNumber(v)} kg';
      chartPoints = stats.history.where((p) => p.best1Rm > 0).toList();
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(
                ex.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${ex.muscleGroup} · ${ex.equipment}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 16),
              ExerciseFormGuideCard(initialExercise: ex),
              const SizedBox(height: 16),
              MinimalCard(
                color: AppColors.surfaceRaised,
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: tiles
                      .map((t) => _PrTile(t.label, t.value))
                      .toList(),
                ),
              ),
              const SizedBox(height: 20),
              if (chartPoints.length >= 2) ...[
                SectionLabel(chartLabel),
                const SizedBox(height: 12),
                SizedBox(
                  height: 180,
                  child: LineChart(
                    LineChartData(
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
                          getTooltipItems: (spots) => spots.map((spot) {
                            final point = chartPoints[spot.spotIndex];
                            final dateLabel = DateFormat('MMM d')
                                .format(dateFromKey(point.dateKey));
                            return LineTooltipItem(
                              '${tooltipFormat(spot.y)}\n$dateLabel',
                              monoStyle(
                                fontSize: 11,
                                color: AppColors.surface,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      titlesData: FlTitlesData(
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (v, _) => Text(
                              formatNumber(v, decimals: 0),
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
                            interval: (chartPoints.length / 4)
                                .ceilToDouble()
                                .clamp(1, 999),
                            getTitlesWidget: (v, _) {
                              final idx = v.round();
                              if (idx < 0 || idx >= chartPoints.length) {
                                return const SizedBox.shrink();
                              }
                              final label = DateFormat('MMM d').format(
                                dateFromKey(chartPoints[idx].dateKey),
                              );
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  label,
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
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: chartPoints
                              .asMap()
                              .entries
                              .map(
                                (e) => FlSpot(
                                  e.key.toDouble(),
                                  chartValue(e.value),
                                ),
                              )
                              .toList(),
                          isCurved: true,
                          preventCurveOverShooting: true,
                          color: AppColors.ink,
                          barWidth: 2,
                          dotData: FlDotData(
                            show: chartPoints.length <= 14,
                            getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                              radius: 3,
                              color: AppColors.ink,
                              strokeWidth: 0,
                            ),
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            color: AppColors.ink.withValues(alpha: 0.05),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else
                const Text(
                  'Log at least 2 sessions to plot progression',
                  style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrTile extends StatelessWidget {
  const _PrTile(this.label, this.value);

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
        const SizedBox(height: 4),
        Text(
          value,
          style: monoStyle(
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
