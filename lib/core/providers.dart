import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai/gemini_client.dart';
import 'backup/backup_service.dart';
import 'db/app_database.dart';
import 'memory/memory_service.dart';
import 'security/ai_config_store.dart';
import 'units/metrics.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final aiConfigStoreProvider = Provider<AiConfigStore>((ref) {
  return AiConfigStore();
});

final aiConfigProvider = FutureProvider<AiConfig>((ref) {
  return ref.watch(aiConfigStoreProvider).load();
});

final geminiClientProvider = Provider<GeminiClient>((ref) {
  return GeminiClient(configStore: ref.watch(aiConfigStoreProvider));
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(databaseProvider));
});

final memoryServiceProvider = Provider<MemoryService>((ref) {
  return MemoryService(ref.watch(databaseProvider));
});

class SelectedDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void setDate(DateTime date) {
    state = DateTime(date.year, date.month, date.day);
  }

  void shiftDays(int delta) {
    state = state.add(Duration(days: delta));
  }

  void goToToday() {
    final now = DateTime.now();
    state = DateTime(now.year, now.month, now.day);
  }
}

final selectedFoodDateProvider =
    NotifierProvider<SelectedDateNotifier, DateTime>(SelectedDateNotifier.new);

final calendarSelectedDateProvider =
    NotifierProvider<SelectedDateNotifier, DateTime>(SelectedDateNotifier.new);

final userProfileProvider = StreamProvider<UserProfile?>((ref) {
  return ref.watch(databaseProvider).watchProfile();
});

final activeGoalTodayProvider = StreamProvider<NutrientGoal?>((ref) {
  final key = toDateKey(DateTime.now());
  return ref.watch(databaseProvider).watchActiveGoalForDate(key);
});

final activeGoalForFoodDateProvider = StreamProvider<NutrientGoal?>((ref) {
  final key = toDateKey(ref.watch(selectedFoodDateProvider));
  return ref.watch(databaseProvider).watchActiveGoalForDate(key);
});

final foodForTodayProvider = StreamProvider<List<FoodLog>>((ref) {
  return ref.watch(databaseProvider).watchFoodForDate(toDateKey(DateTime.now()));
});

final foodForSelectedDateProvider = StreamProvider<List<FoodLog>>((ref) {
  final key = toDateKey(ref.watch(selectedFoodDateProvider));
  return ref.watch(databaseProvider).watchFoodForDate(key);
});

final allFoodLogsProvider = StreamProvider<List<FoodLog>>((ref) {
  return ref.watch(databaseProvider).watchAllFoodLogs();
});

final pendingFoodDraftsProvider = StreamProvider<List<FoodLog>>((ref) {
  return ref.watch(databaseProvider).watchPendingFoodDrafts();
});

final foodCacheProvider = StreamProvider<List<FoodCache>>((ref) {
  return ref.watch(databaseProvider).watchFoodCache();
});

final waterForTodayProvider = StreamProvider<List<WaterLog>>((ref) {
  return ref.watch(databaseProvider).watchWaterForDate(toDateKey(DateTime.now()));
});

final waterForSelectedDateProvider = StreamProvider<List<WaterLog>>((ref) {
  final key = toDateKey(ref.watch(selectedFoodDateProvider));
  return ref.watch(databaseProvider).watchWaterForDate(key);
});

final allWaterLogsProvider = StreamProvider<List<WaterLog>>((ref) {
  return ref.watch(databaseProvider).watchAllWaterLogs();
});

final exercisesProvider = StreamProvider<List<Exercise>>((ref) {
  return ref.watch(databaseProvider).watchExercises();
});

final workoutSessionsProvider = StreamProvider<List<WorkoutSession>>((ref) {
  return ref.watch(databaseProvider).watchWorkoutSessions();
});

final workoutTemplatesProvider = StreamProvider<List<WorkoutTemplate>>((ref) {
  return ref.watch(databaseProvider).watchTemplates();
});

final bodyCompLogsProvider = StreamProvider<List<BodyCompLog>>((ref) {
  return ref.watch(databaseProvider).watchBodyCompLogs();
});

final allWorkoutsDetailProvider =
    FutureProvider<List<WorkoutSessionWithDetails>>((ref) {
  // Recompute whenever sessions stream emits.
  ref.watch(workoutSessionsProvider);
  return ref.watch(databaseProvider).getAllWorkoutsWithDetails();
});

final allGoalsHistoryProvider = StreamProvider<List<NutrientGoal>>((ref) {
  return ref.watch(databaseProvider).watchAllGoals();
});

NutrientGoal resolveGoalForDate(List<NutrientGoal> goals, String dateKey) {
  final sorted = List<NutrientGoal>.from(goals)
    ..sort((a, b) {
      final dateCmp = a.effectiveDate.compareTo(b.effectiveDate);
      return dateCmp != 0 ? dateCmp : a.id.compareTo(b.id);
    });
  NutrientGoal? best;
  for (final g in sorted) {
    if (g.effectiveDate.compareTo(dateKey) <= 0) {
      best = g;
    }
  }
  // Never leak a goal from a future date back onto earlier days.
  return best ??
      NutrientGoal(
        id: 0,
        effectiveDate: dateKey,
        caloriesKcal: 2200,
        proteinG: 150,
        carbsG: 220,
        fatG: 70,
        waterMl: 3000,
      );
}
