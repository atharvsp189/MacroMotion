import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macromotion/core/db/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('profile avatar can be saved and cleared', () async {
    await db.updateProfile(
      name: 'Atharv',
      heightCm: 175,
      avatarFileName: 'avatar_123.jpg',
    );
    var p = await db.getOrCreateProfile();
    expect(p.avatarFileName, 'avatar_123.jpg');

    await db.updateProfile(
      name: 'Atharv',
      heightCm: 175,
      clearAvatar: true,
    );
    p = await db.getOrCreateProfile();
    expect(p.avatarFileName, isNull);
  });

  test('seeds default profile, goal, and cardio/mobility exercises', () async {
    final profile = await db.getOrCreateProfile();
    final exercises = await db.getAllExercises();
    final names = exercises.map((e) => e.name).toSet();
    expect(profile.heightCm, 175.0);
    expect(names, containsAll(['Treadmill', 'Cycling', 'Rowing Machine', 'Ski Erg', 'Warm-Up', 'Stretching', 'Forward Crunches', 'Reverse Crunches']));
    final bench = exercises.firstWhere((e) => e.name == 'Barbell Bench Press');
    final treadmill = exercises.firstWhere((e) => e.name == 'Treadmill');
    expect(bench.formMediaUrl, contains('0025-EIeI8Vf.gif'));
    expect(treadmill.formMediaUrl, contains('0684-y5p0H8a.gif'));
  });

  test('exercise form GIF file and URL can be updated and cleared', () async {
    final ex = await db.findOrCreateExercise(name: 'Kettlebell Swing');
    await db.updateExerciseFormMedia(
      exerciseId: ex.id,
      formMediaFileName: 'form_abc.gif',
      formMediaUrl: 'https://example.com/kb.gif',
    );
    var updated =
        (await db.getAllExercises()).firstWhere((e) => e.id == ex.id);
    expect(updated.formMediaFileName, 'form_abc.gif');
    expect(updated.formMediaUrl, 'https://example.com/kb.gif');

    await db.updateExerciseFormMedia(
      exerciseId: ex.id,
      clearLocalFile: true,
      clearUrl: true,
    );
    updated = (await db.getAllExercises()).firstWhere((e) => e.id == ex.id);
    expect(updated.formMediaFileName, isNull);
    expect(updated.formMediaUrl, isNull);
  });

  test('saves custom exercise and cardio session with rating & calories', () async {
    final custom = await db.findOrCreateExercise(
      name: 'Assault Bike',
      muscleGroup: 'Cardio',
      equipment: 'Machine',
      exerciseType: 'cardio',
      aliases: ['air bike'],
    );
    expect(custom.exerciseType, 'cardio');

    final sessionId = await db.saveCompleteWorkout(
      title: 'Cardio Workout',
      startedAt: DateTime(2026, 12, 31, 10),
      estimatedCaloriesKcal: 230,
      caloriesRange: '202-252 kcal',
      workoutRating: 8.5,
      workoutFeedback: 'Solid cardio mix.',
      entries: [
        WorkoutEntryInput(
          exerciseId: custom.id,
          sets: const [
            WorkoutSetInput(
              reps: 0,
              weightKg: 0,
              durationSeconds: 258,
              distanceMeters: 1000,
              caloriesKcal: 42,
              intensityNote: 'Hard',
            ),
          ],
        ),
      ],
    );
    final detail = await db.getWorkoutSessionDetail(sessionId);
    expect(detail.totalDurationSeconds, 258);
    expect(detail.totalDistanceMeters, 1000);
    expect(detail.session.workoutRating, 8.5);
    expect(detail.session.caloriesRange, '202-252 kcal');

    final stats = await db.getExerciseStats(custom.id);
    expect(stats.sessionsCount, 1);
    expect(stats.bestDurationSeconds, 258);
    expect(stats.bestDistanceMeters, 1000);
    expect(stats.bestCaloriesKcal, 42);
    expect(stats.bestWeightKg, 0);
  });

  test('historical goals resolve by effective date', () async {
    await db.saveNutrientGoal(
      effectiveDate: '2026-01-01',
      caloriesKcal: 2000,
      proteinG: 140,
      carbsG: 200,
      fatG: 65,
      waterMl: 2500,
    );
    await db.saveNutrientGoal(
      effectiveDate: '2026-06-01',
      caloriesKcal: 2400,
      proteinG: 170,
      carbsG: 260,
      fatG: 75,
      waterMl: 3500,
    );

    final jan = await db.getGoalForDate('2026-02-15');
    final jul = await db.getGoalForDate('2026-07-01');
    final beforeAny = await db.getGoalForDate('2025-12-01');
    expect(jan.caloriesKcal, 2000);
    expect(jul.caloriesKcal, 2400);
    // Past dates before a goal change must never inherit a future goal.
    expect(beforeAny.caloriesKcal, 2200);
  });

  test('changing today goal does not rewrite past calendar days', () async {
    await db.saveNutrientGoal(
      effectiveDate: '2026-12-31',
      caloriesKcal: 1800,
      proteinG: 160,
      carbsG: 160,
      fatG: 55,
      waterMl: 3200,
    );

    final yesterday = await db.getGoalForDate('2026-12-30');
    final today = await db.getGoalForDate('2026-12-31');
    final tomorrow = await db.getGoalForDate('2027-01-01');
    expect(yesterday.caloriesKcal, 2200);
    expect(today.caloriesKcal, 1800);
    expect(tomorrow.caloriesKcal, 1800);
  });

  test('food cache increments use count on repeat', () async {
    await db.upsertFoodCache(
      query: '2 Boiled Eggs',
      itemName: 'Boiled eggs',
      portion: '2 large',
      caloriesKcal: 155,
      proteinG: 12.6,
      carbsG: 1.1,
      fatG: 10.6,
    );
    await db.upsertFoodCache(
      query: '2 boiled eggs!',
      itemName: 'Boiled eggs',
      portion: '2 large',
      caloriesKcal: 155,
      proteinG: 12.6,
      carbsG: 1.1,
      fatG: 10.6,
    );
    final cached = await db.findCachedFood('2 boiled eggs');
    expect(cached, isNotNull);
    expect(cached!.useCount, 2);
  });

  test('PR engine marks working-set records and ignores warmups', () async {
    final bench = await db.findOrCreateExercise(name: 'Barbell Bench Press');

    final s1 = await db.saveCompleteWorkout(
      title: 'Push 1',
      startedAt: DateTime(2026, 12, 1, 18),
      entries: [
        WorkoutEntryInput(
          exerciseId: bench.id,
          sets: const [
            WorkoutSetInput(reps: 10, weightKg: 40, isWarmup: true),
            WorkoutSetInput(reps: 8, weightKg: 60),
          ],
        ),
      ],
    );

    final s2 = await db.saveCompleteWorkout(
      title: 'Push 2',
      startedAt: DateTime(2026, 12, 5, 18),
      entries: [
        WorkoutEntryInput(
          exerciseId: bench.id,
          sets: const [
            WorkoutSetInput(reps: 8, weightKg: 60),
            WorkoutSetInput(reps: 8, weightKg: 65),
          ],
        ),
      ],
    );

    final d1 = await db.getWorkoutSessionDetail(s1);
    final d2 = await db.getWorkoutSessionDetail(s2);
    expect(d1.entries.single.sets[0].isPr, isFalse); // warmup
    expect(d1.entries.single.sets[1].isPr, isTrue); // first working set
    expect(d2.entries.single.sets[0].isPr, isFalse); // tie with 60x8
    expect(d2.entries.single.sets[1].isPr, isTrue); // new PR 65x8

    // Deleting session 1 keeps session 2's first set promoted as PR.
    await db.deleteWorkoutSession(s1);
    final d2After = await db.getWorkoutSessionDetail(s2);
    expect(d2After.entries.single.sets[0].isPr, isTrue);
    expect(d2After.entries.single.sets[1].isPr, isTrue);
  });

  test('full JSON backup and restore round-trips all data', () async {
    await db.insertFoodLog(
      FoodLogsCompanion.insert(
        loggedAt: '2026-12-30T08:00:00',
        dateKey: '2026-12-30',
        mealType: 'breakfast',
        itemName: 'Oats',
        caloriesKcal: const Value(300),
      ),
    );
    await db.addWater(when: DateTime(2026, 12, 30, 9), amountMl: 500);
    final json = await db.exportAllTablesAsJson();

    // Restore into a fresh database.
    final fresh = AppDatabase(NativeDatabase.memory());
    await fresh.restoreAllTablesFromJson(json);
    final foods = await fresh.watchFoodForDate('2026-12-30').first;
    final waters = await fresh.watchWaterForDate('2026-12-30').first;
    expect(foods.length, 1);
    expect(foods.single.itemName, 'Oats');
    expect(waters.single.amountMl, 500);
    await fresh.close();
  });
}
