import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../app/theme.dart';
import '../../core/db/app_database.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';
import '../nutrition/food_sheets.dart';
import '../workouts/voice_workout_sheet.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final selectedDay = ref.watch(calendarSelectedDateProvider);
    final allFood = ref.watch(allFoodLogsProvider).asData?.value ?? [];
    final allWater = ref.watch(allWaterLogsProvider).asData?.value ?? [];
    final allWorkouts = ref.watch(allWorkoutsDetailProvider).asData?.value ?? [];
    final allBody = ref.watch(bodyCompLogsProvider).asData?.value ?? [];
    final goalsHistory = ref.watch(allGoalsHistoryProvider).asData?.value ?? [];

    final caloriesByDay = <String, double>{};
    final proteinByDay = <String, double>{};
    final carbsByDay = <String, double>{};
    final fatByDay = <String, double>{};
    for (final f in allFood) {
      if (f.status != 'confirmed') continue;
      caloriesByDay[f.dateKey] =
          (caloriesByDay[f.dateKey] ?? 0) + f.caloriesKcal;
      proteinByDay[f.dateKey] = (proteinByDay[f.dateKey] ?? 0) + f.proteinG;
      carbsByDay[f.dateKey] = (carbsByDay[f.dateKey] ?? 0) + f.carbsG;
      fatByDay[f.dateKey] = (fatByDay[f.dateKey] ?? 0) + f.fatG;
    }

    final waterByDay = <String, int>{};
    for (final w in allWater) {
      waterByDay[w.dateKey] = (waterByDay[w.dateKey] ?? 0) + w.amountMl;
    }

    final workoutDays = <String>{};
    for (final w in allWorkouts) {
      if (w.session.status == 'confirmed') {
        workoutDays.add(w.session.dateKey);
      }
    }

    final selectedKey = toDateKey(selectedDay);
    final dayGoal = resolveGoalForDate(goalsHistory, selectedKey);
    final dayMeals = allFood
        .where((f) => f.dateKey == selectedKey && f.status == 'confirmed')
        .toList();
    final dayWorkouts =
        allWorkouts.where((w) => w.session.dateKey == selectedKey).toList();
    final dayBody = allBody.where((b) => b.dateKey == selectedKey).toList();

    final dayCal = caloriesByDay[selectedKey] ?? 0;
    final dayP = proteinByDay[selectedKey] ?? 0;
    final dayC = carbsByDay[selectedKey] ?? 0;
    final dayF = fatByDay[selectedKey] ?? 0;
    final dayWater = waterByDay[selectedKey] ?? 0;
    final isTodaySelected = isSameDay(selectedDay, DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          if (!isTodaySelected)
            TextButton(
              onPressed: () {
                final now = DateTime.now();
                setState(() => _focusedDay = now);
                ref.read(calendarSelectedDateProvider.notifier).goToToday();
              },
              child: const Text('Today'),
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          MinimalCard(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
            child: Column(
              children: [
                TableCalendar<String>(
                  firstDay: DateTime(2020),
                  lastDay: DateTime.now().add(const Duration(days: 365)),
                  focusedDay: _focusedDay,
                  selectedDayPredicate: (d) => isSameDay(d, selectedDay),
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  rowHeight: 44,
                  daysOfWeekHeight: 24,
                  headerStyle: const HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                    headerPadding: EdgeInsets.symmetric(vertical: 8),
                    leftChevronIcon: Icon(
                      LucideIcons.chevronLeft,
                      size: 18,
                      color: AppColors.inkSecondary,
                    ),
                    rightChevronIcon: Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: AppColors.inkSecondary,
                    ),
                    titleTextStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                  daysOfWeekStyle: const DaysOfWeekStyle(
                    weekdayStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkMuted,
                    ),
                    weekendStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  calendarStyle: CalendarStyle(
                    defaultTextStyle: monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.ink,
                    ),
                    weekendTextStyle: monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.inkSecondary,
                    ),
                    todayDecoration: const BoxDecoration(
                      color: AppColors.surfaceRaised,
                      shape: BoxShape.circle,
                    ),
                    todayTextStyle: monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                    selectedDecoration: const BoxDecoration(
                      color: AppColors.ink,
                      shape: BoxShape.circle,
                    ),
                    selectedTextStyle: monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.surface,
                    ),
                    outsideDaysVisible: false,
                    cellMargin: const EdgeInsets.all(4),
                  ),
                  onDaySelected: (sel, foc) {
                    setState(() => _focusedDay = foc);
                    ref.read(calendarSelectedDateProvider.notifier).setDate(sel);
                  },
                  onPageChanged: (foc) => _focusedDay = foc,
                  calendarBuilders: CalendarBuilders(
                    markerBuilder: (ctx, day, _) {
                      final key = toDateKey(day);
                      final hasWorkout = workoutDays.contains(key);
                      final cal = caloriesByDay[key] ?? 0;
                      final goal = resolveGoalForDate(goalsHistory, key);
                      final hasFood = cal > 0;
                      final hitWater = (waterByDay[key] ?? 0) >= goal.waterMl;

                      if (!hasWorkout && !hasFood && !hitWater) {
                        return const SizedBox.shrink();
                      }
                      final dots = <Color>[];
                      if (hasWorkout) dots.add(AppColors.success);
                      if (hasFood) {
                        if (cal > goal.caloriesKcal * 1.05) {
                          dots.add(AppColors.danger);
                        } else if (cal >= goal.caloriesKcal * 0.7) {
                          dots.add(AppColors.ink);
                        } else {
                          dots.add(AppColors.warning);
                        }
                      }
                      if (hitWater) dots.add(AppColors.water);

                      final selected = isSameDay(day, selectedDay);
                      return Positioned(
                        bottom: 4,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: dots
                              .map(
                                (c) => Container(
                                  width: 4,
                                  height: 4,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.surface
                                            .withValues(alpha: 0.85)
                                        : c,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                const Divider(height: 1, indent: 12, endIndent: 12),
                const SizedBox(height: 12),
                const Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _LegendItem(color: AppColors.success, label: 'Workout'),
                    _LegendItem(color: AppColors.ink, label: 'On target'),
                    _LegendItem(color: AppColors.warning, label: 'Under 70%'),
                    _LegendItem(color: AppColors.danger, label: 'Over'),
                    _LegendItem(color: AppColors.water, label: 'Water'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          SectionLabel(
            formatDisplayDate(selectedDay),
            trailing: InkWell(
              onTap: () => _editDayGoal(context, ref, selectedKey, dayGoal),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Goal ${formatNumber(dayGoal.caloriesKcal, decimals: 0)} kcal',
                      style: monoStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      LucideIcons.pencil,
                      size: 12,
                      color: AppColors.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          MinimalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CalorieRing(
                      consumed: dayCal,
                      goal: dayGoal.caloriesKcal,
                      size: 88,
                      strokeWidth: 7,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          MacroBar(
                            label: 'Protein',
                            value: dayP,
                            goal: dayGoal.proteinG,
                            color: AppColors.protein,
                          ),
                          const SizedBox(height: 8),
                          MacroBar(
                            label: 'Carbs',
                            value: dayC,
                            goal: dayGoal.carbsG,
                            color: AppColors.carbs,
                          ),
                          const SizedBox(height: 8),
                          MacroBar(
                            label: 'Fat',
                            value: dayF,
                            goal: dayGoal.fatG,
                            color: AppColors.fat,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                MacroBar(
                  label: 'Water',
                  value: dayWater.toDouble(),
                  goal: dayGoal.waterMl.toDouble(),
                  color: AppColors.water,
                  unit: ' ml',
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          ref
                              .read(selectedFoodDateProvider.notifier)
                              .setDate(selectedDay);
                          context.go('/food');
                        },
                        child: Text(
                          dayMeals.isEmpty
                              ? 'Open food'
                              : 'View ${dayMeals.length} meal${dayMeals.length == 1 ? '' : 's'}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => showAddFoodSheet(
                          context,
                          ref,
                          targetDate: selectedDay,
                        ),
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Add meal'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          MinimalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Workouts',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => showVoiceWorkoutSheet(
                        context,
                        ref,
                        targetDate: selectedDay,
                      ),
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(LucideIcons.mic, size: 14),
                      label: const Text('Log'),
                    ),
                  ],
                ),
                if (dayWorkouts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'No workout logged',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  )
                else ...[
                  const SizedBox(height: 8),
                  ...dayWorkouts.map((w) {
                    final isPending = w.session.status == 'pending_parse';
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          StatusDot(
                            color: isPending
                                ? AppColors.warning
                                : AppColors.success,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              w.session.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (w.totalPrs > 0) ...[
                            PillBadge(
                              label: '${w.totalPrs} PR',
                              color: AppColors.success,
                              background: AppColors.successTint,
                              mono: true,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            w.totalVolume > 0
                                ? '${w.totalSets} sets · ${formatVolume(w.totalVolume)}'
                                : (w.session.caloriesRange.isNotEmpty
                                    ? w.session.caloriesRange
                                    : (w.totalCalories > 0
                                        ? '~${formatNumber(w.totalCalories, decimals: 0)} kcal'
                                        : '${w.entries.length} activities')),
                            style: monoStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),

          if (dayBody.isNotEmpty) ...[
            const SizedBox(height: 12),
            MinimalCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.scale,
                    size: 16,
                    color: AppColors.inkSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Body log',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '${formatNumber(dayBody.first.weightKg)} kg · BMI ${dayBody.first.bmi.toStringAsFixed(1)}'
                    '${dayBody.first.bodyFatPct != null ? ' · ${formatNumber(dayBody.first.bodyFatPct!)}% BF' : ''}',
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editDayGoal(
    BuildContext context,
    WidgetRef ref,
    String dateKey,
    NutrientGoal current,
  ) async {
    String calText = formatNumber(current.caloriesKcal, decimals: 0);
    String pText = formatNumber(current.proteinG, decimals: 0);
    String cText = formatNumber(current.carbsG, decimals: 0);
    String fText = formatNumber(current.fatG, decimals: 0);
    String wText = current.waterMl.toString();

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Goal from $dateKey'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Applies from this date forward until the next change. Earlier days stay unchanged.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.inkMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: calText,
                      onChanged: (v) => calText = v,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Calories',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: wText,
                      onChanged: (v) => wText = v,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Water (ml)',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: pText,
                      onChanged: (v) => pText = v,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'P (g)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: cText,
                      onChanged: (v) => cText = v,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'C (g)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: fText,
                      onChanged: (v) => fText = v,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'F (g)',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == true) {
      final cal = double.tryParse(calText.trim()) ?? current.caloriesKcal;
      final p = double.tryParse(pText.trim()) ?? current.proteinG;
      final c = double.tryParse(cText.trim()) ?? current.carbsG;
      final f = double.tryParse(fText.trim()) ?? current.fatG;
      final w = int.tryParse(wText.trim()) ?? current.waterMl;
      await ref.read(databaseProvider).saveNutrientGoal(
            effectiveDate: dateKey,
            caloriesKcal: cal,
            proteinG: p,
            carbsG: c,
            fatG: f,
            waterMl: w,
          );
    }
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusDot(color: color, size: 6),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.inkMuted,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
