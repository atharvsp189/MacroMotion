import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';
import '../body_comp/body_log_sheet.dart';
import '../nutrition/food_sheets.dart';
import '../workouts/voice_workout_sheet.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).asData?.value;
    final goal = ref.watch(activeGoalTodayProvider).asData?.value;
    final foods = ref.watch(foodForTodayProvider).asData?.value ?? [];
    final waterLogs = ref.watch(waterForTodayProvider).asData?.value ?? [];
    final workouts = ref.watch(allWorkoutsDetailProvider).asData?.value ?? [];
    final bodyLogs = ref.watch(bodyCompLogsProvider).asData?.value ?? [];
    final aiCfg = ref.watch(aiConfigProvider).asData?.value;

    final todayKey = toDateKey(DateTime.now());
    final confirmedFood =
        foods.where((e) => e.status == 'confirmed').toList();
    final cal = confirmedFood.fold<double>(0, (s, e) => s + e.caloriesKcal);
    final protein = confirmedFood.fold<double>(0, (s, e) => s + e.proteinG);
    final carbs = confirmedFood.fold<double>(0, (s, e) => s + e.carbsG);
    final fat = confirmedFood.fold<double>(0, (s, e) => s + e.fatG);
    final water = waterLogs.fold<int>(0, (s, w) => s + w.amountMl);

    final targetCal = goal?.caloriesKcal ?? 2200;
    final targetP = goal?.proteinG ?? 150;
    final targetC = goal?.carbsG ?? 220;
    final targetF = goal?.fatG ?? 70;
    final targetWater = goal?.waterMl ?? 3000;

    final todayWorkouts =
        workouts.where((w) => w.session.dateKey == todayKey).toList();
    final burnedKcal = todayWorkouts.fold<double>(
      0,
      (s, w) => s + (w.session.estimatedCaloriesKcal ?? w.totalCalories),
    );
    final todaySets = todayWorkouts.fold<int>(0, (s, w) => s + w.totalSets);
    final todayVolume =
        todayWorkouts.fold<double>(0, (s, w) => s + w.totalVolume);
    final todayPrs = todayWorkouts.fold<int>(0, (s, w) => s + w.totalPrs);
    final latestBody = bodyLogs.isEmpty ? null : bodyLogs.first;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: GestureDetector(
          onTap: () => context.push('/settings'),
          behavior: HitTestBehavior.opaque,
          child: Row(
            children: [
              _TodayAvatar(
                fileName: profile?.avatarFileName,
                name: profile?.name ?? 'M',
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatDisplayDate(DateTime.now()),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                      color: AppColors.ink,
                    ),
                  ),
                  if (profile?.name.isNotEmpty == true)
                    Text(
                      profile!.name,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (aiCfg != null && !aiCfg.hasKey) ...[
            MinimalCard(
              color: AppColors.surfaceRaised,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              onTap: () => context.push('/settings'),
              child: const Row(
                children: [
                  Icon(LucideIcons.key, size: 16, color: AppColors.inkSecondary),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Add an API key in Settings to enable photo and voice logging',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: AppColors.inkMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Primary moment: daily energy dial & macro ledger
          MinimalCard(
            padding: const EdgeInsets.all(20),
            onTap: () {
              ref.read(selectedFoodDateProvider.notifier).goToToday();
              context.go('/food');
            },
            child: Column(
              children: [
                Row(
                  children: [
                    CalorieRing(consumed: cal, goal: targetCal, size: 116),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        children: [
                          _LedgerStatRow(
                            label: 'Consumed',
                            value: '${formatNumber(cal, decimals: 0)} kcal',
                          ),
                          const SizedBox(height: 12),
                          _LedgerStatRow(
                            label: 'Goal',
                            value:
                                '${formatNumber(targetCal, decimals: 0)} kcal',
                            muted: true,
                          ),
                          const SizedBox(height: 12),
                          _LedgerStatRow(
                            label: 'Workout burn',
                            value: burnedKcal > 0
                                ? '${formatNumber(burnedKcal, decimals: 0)} kcal'
                                : '—',
                            valueColor: burnedKcal > 0
                                ? AppColors.success
                                : AppColors.inkMuted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 16),
                MacroBar(
                  label: 'Protein',
                  value: protein,
                  goal: targetP,
                  color: AppColors.protein,
                ),
                const SizedBox(height: 12),
                MacroBar(
                  label: 'Carbs',
                  value: carbs,
                  goal: targetC,
                  color: AppColors.carbs,
                ),
                const SizedBox(height: 12),
                MacroBar(
                  label: 'Fat',
                  value: fat,
                  goal: targetF,
                  color: AppColors.fat,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Quick capture actions
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showVoiceWorkoutSheet(
                    context,
                    ref,
                    targetDate: DateTime.now(),
                  ),
                  icon: const Icon(LucideIcons.mic, size: 16),
                  label: const Text('Voice log'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showAddFoodSheet(
                    context,
                    ref,
                    targetDate: DateTime.now(),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('Add meal'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Hydration
          const SectionLabel('Hydration'),
          const SizedBox(height: 8),
          MinimalCard(
            child: Column(
              children: [
                MacroBar(
                  label: 'Water',
                  value: water.toDouble(),
                  goal: targetWater.toDouble(),
                  color: AppColors.water,
                  unit: ' ml',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _WaterButton(
                        label: '+250 ml',
                        onPressed: () => ref.read(databaseProvider).addWater(
                              when: DateTime.now(),
                              amountMl: 250,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _WaterButton(
                        label: '+500 ml',
                        onPressed: () => ref.read(databaseProvider).addWater(
                              when: DateTime.now(),
                              amountMl: 500,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _WaterButton(
                        label: 'Custom',
                        mono: false,
                        onPressed: () => showCustomWaterSheet(context, ref),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Workout & Weight snapshot
          const SectionLabel('Training & body'),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MinimalCard(
                    onTap: () => context.go('/workouts'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              LucideIcons.dumbbell,
                              size: 16,
                              color: AppColors.inkMuted,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Workout',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (todayWorkouts.isEmpty) ...[
                          const Text(
                            'Rest or pending',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Tap to log',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ] else ...[
                          Text(
                            todayWorkouts.first.session.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            todayVolume > 0
                                ? '$todaySets sets · ${formatVolume(todayVolume)}'
                                : (burnedKcal > 0
                                    ? '~${formatNumber(burnedKcal, decimals: 0)} kcal'
                                    : '${todayWorkouts.first.entries.length} activities'),
                            style: monoStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                          if (todayPrs > 0) ...[
                            const SizedBox(height: 8),
                            PillBadge(
                              label: '$todayPrs PR',
                              color: AppColors.success,
                              background: AppColors.successTint,
                              dotColor: AppColors.success,
                              mono: true,
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MinimalCard(
                    onTap: () => showBodyLogSheet(context, ref),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              LucideIcons.scale,
                              size: 16,
                              color: AppColors.inkMuted,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Weight',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (latestBody == null) ...[
                          const Text(
                            'No entry',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Tap to log',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ] else ...[
                          Text(
                            '${formatNumber(latestBody.weightKg)} kg',
                            style: monoStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'BMI ${latestBody.bmi.toStringAsFixed(1)} · ${bmiCategory(latestBody.bmi)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (confirmedFood.isNotEmpty) ...[
            const SizedBox(height: 24),
            SectionLabel(
              'Logged meals',
              trailing: TextButton(
                onPressed: () {
                  ref.read(selectedFoodDateProvider.notifier).goToToday();
                  context.go('/food');
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'View all',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            GroupedCard(
              children: confirmedFood.take(4).map((item) {
                return InkWell(
                  onTap: () {
                    ref.read(selectedFoodDateProvider.notifier).goToToday();
                    context.go('/food');
                  },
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
                                item.itemName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${formatMealLabel(item.mealType)} · P ${formatNumber(item.proteinG, decimals: 0)}g · C ${formatNumber(item.carbsG, decimals: 0)}g · F ${formatNumber(item.fatG, decimals: 0)}g',
                                style: monoStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          formatNumber(item.caloriesKcal, decimals: 0),
                          style: monoStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 24),
          MinimalCard(
            onTap: () => context.push('/memory'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: const Row(
              children: [
                Icon(
                  LucideIcons.messageSquare,
                  size: 18,
                  color: AppColors.inkSecondary,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Coach',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                          color: AppColors.ink,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Ask about today’s macros or training',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerStatRow extends StatelessWidget {
  const _LedgerStatRow({
    required this.label,
    required this.value,
    this.muted = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool muted;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: muted ? AppColors.inkMuted : AppColors.inkSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: monoStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: valueColor ??
                (muted ? AppColors.inkSecondary : AppColors.ink),
          ),
        ),
      ],
    );
  }
}

class _WaterButton extends StatelessWidget {
  const _WaterButton({
    required this.label,
    required this.onPressed,
    this.mono = true,
  });

  final String label;
  final VoidCallback onPressed;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surfaceRaised,
        side: const BorderSide(color: AppColors.border),
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      child: Text(
        label,
        style: mono
            ? monoStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              )
            : const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
      ),
    );
  }
}

class _TodayAvatar extends ConsumerWidget {
  const _TodayAvatar({required this.fileName, required this.name});

  final String? fileName;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'M';
    if (fileName == null || fileName!.isEmpty) {
      return Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
      );
    }
    return FutureBuilder<File>(
      future: ref.read(backupServiceProvider).resolveAttachmentFile(fileName!),
      builder: (ctx, snap) {
        final file = snap.data;
        if (file == null || !file.existsSync()) {
          return Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.surfaceRaised,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          );
        }
        return CircleAvatar(
          radius: 18,
          backgroundImage: FileImage(file),
          backgroundColor: AppColors.surfaceRaised,
        );
      },
    );
  }
}
