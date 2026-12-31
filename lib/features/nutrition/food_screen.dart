import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../core/db/app_database.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';
import 'food_sheets.dart';

class FoodScreen extends ConsumerWidget {
  const FoodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedFoodDateProvider);
    final goal = ref.watch(activeGoalForFoodDateProvider).asData?.value;
    final foodsAsync = ref.watch(foodForSelectedDateProvider);
    final waterLogs =
        ref.watch(waterForSelectedDateProvider).asData?.value ?? [];
    final drafts = ref.watch(pendingFoodDraftsProvider).asData?.value ?? [];

    final totalWater = waterLogs.fold<int>(0, (sum, w) => sum + w.amountMl);
    final targetCal = goal?.caloriesKcal ?? 2200;
    final targetP = goal?.proteinG ?? 150;
    final targetC = goal?.carbsG ?? 220;
    final targetF = goal?.fatG ?? 70;
    final targetWater = goal?.waterMl ?? 3000;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Food'),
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
        onPressed: () => showAddFoodSheet(
          context,
          ref,
          targetDate: selectedDate,
        ),
        icon: const Icon(LucideIcons.plus, size: 18),
        label: const Text('Add meal'),
      ),
      body: foodsAsync.when(
        data: (allItems) {
          final confirmed =
              allItems.where((e) => e.status == 'confirmed').toList();
          final cal = confirmed.fold<double>(0, (s, e) => s + e.caloriesKcal);
          final p = confirmed.fold<double>(0, (s, e) => s + e.proteinG);
          final c = confirmed.fold<double>(0, (s, e) => s + e.carbsG);
          final f = confirmed.fold<double>(0, (s, e) => s + e.fatG);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              // Date switcher
              MinimalCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        LucideIcons.chevronLeft,
                        size: 18,
                        color: AppColors.inkSecondary,
                      ),
                      onPressed: () => ref
                          .read(selectedFoodDateProvider.notifier)
                          .shiftDays(-1),
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate:
                                DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null) {
                            ref
                                .read(selectedFoodDateProvider.notifier)
                                .setDate(picked);
                          }
                        },
                        child: SizedBox(
                          height: 40,
                          child: Center(
                            child: Text(
                              formatDisplayDate(selectedDate),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: AppColors.inkSecondary,
                      ),
                      onPressed: () => ref
                          .read(selectedFoodDateProvider.notifier)
                          .shiftDays(1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Unified nutrition + hydration summary card
              MinimalCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        CalorieRing(
                          consumed: cal,
                          goal: targetCal,
                          size: 96,
                          strokeWidth: 7,
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            children: [
                              MacroBar(
                                label: 'Protein',
                                value: p,
                                goal: targetP,
                                color: AppColors.protein,
                              ),
                              const SizedBox(height: 8),
                              MacroBar(
                                label: 'Carbs',
                                value: c,
                                goal: targetC,
                                color: AppColors.carbs,
                              ),
                              const SizedBox(height: 8),
                              MacroBar(
                                label: 'Fat',
                                value: f,
                                goal: targetF,
                                color: AppColors.fat,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    MacroBar(
                      label: 'Water',
                      value: totalWater.toDouble(),
                      goal: targetWater.toDouble(),
                      color: AppColors.water,
                      unit: ' ml',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _WaterQuickBtn(
                          label: '+250 ml',
                          onTap: () => ref.read(databaseProvider).addWater(
                                when: DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day,
                                  DateTime.now().hour,
                                  DateTime.now().minute,
                                ),
                                amountMl: 250,
                              ),
                        ),
                        const SizedBox(width: 8),
                        _WaterQuickBtn(
                          label: '+500 ml',
                          onTap: () => ref.read(databaseProvider).addWater(
                                when: DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day,
                                  DateTime.now().hour,
                                  DateTime.now().minute,
                                ),
                                amountMl: 500,
                              ),
                        ),
                        const SizedBox(width: 8),
                        _WaterQuickBtn(
                          label: 'Custom',
                          mono: false,
                          onTap: () => showCustomWaterSheet(
                            context,
                            ref,
                            targetDate: selectedDate,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (drafts.isNotEmpty) ...[
                const SizedBox(height: 16),
                MinimalCard(
                  color: AppColors.warningTint,
                  borderColor: AppColors.warning.withValues(alpha: 0.25),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.cloudOff,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${drafts.length} pending offline draft${drafts.length == 1 ? '' : 's'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...drafts.map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  d.rawInput.isNotEmpty
                                      ? d.rawInput
                                      : d.itemName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.inkSecondary,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => showAddFoodSheet(
                                  context,
                                  ref,
                                  targetDate: dateFromKey(d.dateKey),
                                  existingDraft: d,
                                ),
                                child: const Text('Review'),
                              ),
                              IconButton(
                                icon: const Icon(
                                  LucideIcons.trash2,
                                  size: 16,
                                  color: AppColors.inkMuted,
                                ),
                                onPressed: () => ref
                                    .read(databaseProvider)
                                    .deleteFoodLog(d.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),
              ...['breakfast', 'lunch', 'dinner', 'snack'].map((mealType) {
                final items =
                    confirmed.where((e) => e.mealType == mealType).toList();
                final subtotal =
                    items.fold<double>(0, (s, e) => s + e.caloriesKcal);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GroupedCard(
                    children: [
                      InkWell(
                        onTap: () => showAddFoodSheet(
                          context,
                          ref,
                          targetDate: selectedDate,
                          initialMealType: mealType,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          formatMealLabel(mealType),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        if (subtotal > 0) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            '${formatNumber(subtotal, decimals: 0)} kcal',
                                            style: monoStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w400,
                                              color: AppColors.inkMuted,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (items.isEmpty) ...[
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Tap to add',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.inkSubtle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Add ${formatMealLabel(mealType)}',
                                icon: const Icon(
                                  LucideIcons.plus,
                                  size: 18,
                                  color: AppColors.inkSecondary,
                                ),
                                onPressed: () => showAddFoodSheet(
                                  context,
                                  ref,
                                  targetDate: selectedDate,
                                  initialMealType: mealType,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (items.isNotEmpty)
                        ...items.map(
                          (item) => InkWell(
                            onTap: () => _editLoggedFood(context, ref, item),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.itemName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w500,
                                            fontSize: 14,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${item.portion} · P ${formatNumber(item.proteinG, decimals: 0)}g · C ${formatNumber(item.carbsG, decimals: 0)}g · F ${formatNumber(item.fatG, decimals: 0)}g',
                                          style: monoStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w400,
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatNumber(item.caloriesKcal,
                                        decimals: 0),
                                    style: monoStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      LucideIcons.trash2,
                                      size: 16,
                                      color: AppColors.inkMuted,
                                    ),
                                    onPressed: () => ref
                                        .read(databaseProvider)
                                        .deleteFoodLog(item.id),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Future<void> _editLoggedFood(
    BuildContext context,
    WidgetRef ref,
    FoodLog item,
  ) async {
    String name = item.itemName;
    String cal = formatNumber(item.caloriesKcal, decimals: 0);
    String p = formatNumber(item.proteinG, decimals: 0);
    String c = formatNumber(item.carbsG, decimals: 0);
    String f = formatNumber(item.fatG, decimals: 0);

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit food'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                onChanged: (v) => name = v,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: cal,
                onChanged: (v) => cal = v,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Calories'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: p,
                      onChanged: (v) => p = v,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'P (g)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: c,
                      onChanged: (v) => c = v,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'C (g)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: f,
                      onChanged: (v) => f = v,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'F (g)'),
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
      await ref.read(databaseProvider).updateFoodLog(
            item.id,
            FoodLogsCompanion(
              itemName: Value(name.trim().isEmpty ? item.itemName : name.trim()),
              caloriesKcal:
                  Value(double.tryParse(cal.trim()) ?? item.caloriesKcal),
              proteinG: Value(double.tryParse(p.trim()) ?? item.proteinG),
              carbsG: Value(double.tryParse(c.trim()) ?? item.carbsG),
              fatG: Value(double.tryParse(f.trim()) ?? item.fatG),
            ),
          );
    }
  }
}

class _WaterQuickBtn extends StatelessWidget {
  const _WaterQuickBtn({
    required this.label,
    required this.onTap,
    this.mono = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceRaised,
          side: const BorderSide(color: AppColors.border),
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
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
      ),
    );
  }
}
