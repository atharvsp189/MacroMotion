import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../units/metrics.dart';
import 'seed_exercises.dart';

part 'app_database.g.dart';

class UserProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withDefault(const Constant('Athlete'))();
  RealColumn get heightCm => real().withDefault(const Constant(175.0))();
  TextColumn get unitSystem => text().withDefault(const Constant('metric'))();
  TextColumn get birthDate => text().nullable()();
  TextColumn get sex => text().nullable()();
  TextColumn get avatarFileName => text().nullable()();
}

class NutrientGoals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get effectiveDate => text()();
  RealColumn get caloriesKcal => real()();
  RealColumn get proteinG => real()();
  RealColumn get carbsG => real()();
  RealColumn get fatG => real()();
  IntColumn get waterMl => integer()();
}

class FoodLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get loggedAt => text()();
  TextColumn get dateKey => text()();
  TextColumn get mealType => text()();
  TextColumn get rawInput => text().withDefault(const Constant(''))();
  TextColumn get status => text().withDefault(const Constant('confirmed'))();
  TextColumn get itemName => text()();
  TextColumn get portion => text().withDefault(const Constant('1 serving'))();
  RealColumn get caloriesKcal => real().withDefault(const Constant(0))();
  RealColumn get proteinG => real().withDefault(const Constant(0))();
  RealColumn get carbsG => real().withDefault(const Constant(0))();
  RealColumn get fatG => real().withDefault(const Constant(0))();
  TextColumn get aiNotes => text().withDefault(const Constant(''))();
}

class FoodCaches extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get normalizedQuery => text().unique()();
  TextColumn get itemName => text()();
  TextColumn get portion => text().withDefault(const Constant('1 serving'))();
  RealColumn get caloriesKcal => real()();
  RealColumn get proteinG => real()();
  RealColumn get carbsG => real()();
  RealColumn get fatG => real()();
  IntColumn get useCount => integer().withDefault(const Constant(1))();
  TextColumn get lastUsedAt => text()();
}

class WaterLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get loggedAt => text()();
  TextColumn get dateKey => text()();
  IntColumn get amountMl => integer()();
}

class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text().unique()();
  TextColumn get muscleGroup => text()();
  TextColumn get equipment => text()();
  TextColumn get aliasesJson => text().withDefault(const Constant('[]'))();
  TextColumn get exerciseType => text().withDefault(const Constant('strength'))();
  TextColumn get formMediaFileName => text().nullable()();
  TextColumn get formMediaUrl => text().nullable()();
}

class WorkoutTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get createdAt => text()();
}

class TemplateExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get templateId =>
      integer().references(WorkoutTemplates, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId =>
      integer().references(Exercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get orderIndex => integer()();
  IntColumn get targetSets => integer().withDefault(const Constant(3))();
  IntColumn get targetReps => integer().withDefault(const Constant(10))();
  RealColumn get targetWeightKg => real().withDefault(const Constant(0))();
}

class WorkoutSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get startedAt => text()();
  TextColumn get dateKey => text()();
  TextColumn get endedAt => text().nullable()();
  IntColumn get templateId => integer()
      .nullable()
      .references(WorkoutTemplates, #id, onDelete: KeyAction.setNull)();
  TextColumn get rawTranscript => text().withDefault(const Constant(''))();
  TextColumn get status => text().withDefault(const Constant('confirmed'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  RealColumn get estimatedCaloriesKcal => real().nullable()();
  TextColumn get caloriesRange => text().withDefault(const Constant(''))();
  RealColumn get workoutRating => real().nullable()();
  TextColumn get workoutFeedback => text().withDefault(const Constant(''))();
}

class WorkoutEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(WorkoutSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId =>
      integer().references(Exercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get orderIndex => integer()();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

class WorkoutSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get entryId =>
      integer().references(WorkoutEntries, #id, onDelete: KeyAction.cascade)();
  IntColumn get setNumber => integer()();
  IntColumn get reps => integer()();
  RealColumn get weightKg => real()();
  BoolColumn get isWarmup => boolean().withDefault(const Constant(false))();
  BoolColumn get isPr => boolean().withDefault(const Constant(false))();
  RealColumn get estimated1Rm => real().withDefault(const Constant(0))();
  IntColumn get durationSeconds => integer().nullable()();
  RealColumn get distanceMeters => real().nullable()();
  RealColumn get caloriesKcal => real().nullable()();
  TextColumn get intensityNote => text().withDefault(const Constant(''))();
}

class BodyCompLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get measuredAt => text()();
  TextColumn get dateKey => text()();
  RealColumn get heightCm => real()();
  RealColumn get weightKg => real()();
  RealColumn get bmi => real()();
  RealColumn get bodyFatPct => real().nullable()();
  RealColumn get skeletalMuscleKg => real().nullable()();
  RealColumn get visceralFatLevel => real().nullable()();
  RealColumn get bmrKcal => real().nullable()();
  RealColumn get bodyWaterPct => real().nullable()();
  TextColumn get source => text().withDefault(const Constant('manual'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

class BodyAttachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bodyCompLogId =>
      integer().references(BodyCompLogs, #id, onDelete: KeyAction.cascade)();
  TextColumn get fileName => text()();
  TextColumn get attachmentType => text()();
  TextColumn get caption => text().withDefault(const Constant(''))();
  TextColumn get createdAt => text()();
}

@DriftDatabase(tables: [
  UserProfiles,
  NutrientGoals,
  FoodLogs,
  FoodCaches,
  WaterLogs,
  Exercises,
  WorkoutTemplates,
  TemplateExercises,
  WorkoutSessions,
  WorkoutEntries,
  WorkoutSets,
  BodyCompLogs,
  BodyAttachments,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedDefaults();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(exercises, exercises.exerciseType);
            await m.addColumn(
              workoutSessions,
              workoutSessions.estimatedCaloriesKcal,
            );
            await m.addColumn(workoutSessions, workoutSessions.caloriesRange);
            await m.addColumn(workoutSessions, workoutSessions.workoutRating);
            await m.addColumn(workoutSessions, workoutSessions.workoutFeedback);
            await m.addColumn(workoutSets, workoutSets.durationSeconds);
            await m.addColumn(workoutSets, workoutSets.distanceMeters);
            await m.addColumn(workoutSets, workoutSets.caloriesKcal);
            await m.addColumn(workoutSets, workoutSets.intensityNote);
            await _seedExercisesOnly();
          }
          if (from < 3) {
            await m.addColumn(userProfiles, userProfiles.avatarFileName);
          }
          if (from < 4) {
            await m.addColumn(exercises, exercises.formMediaFileName);
            await m.addColumn(exercises, exercises.formMediaUrl);
            await _backfillSeedFormMediaUrls();
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _backfillSeedFormMediaUrls() async {
    for (final e in kSeedExercises) {
      final url = e.formMediaUrl;
      if (url == null) continue;
      final norm = normalizeText(e.name);
      await (update(exercises)
            ..where(
              (t) => t.normalizedName.equals(norm) & t.formMediaUrl.isNull(),
            ))
          .write(ExercisesCompanion(formMediaUrl: Value(url)));
    }
  }

  Future<void> _seedExercisesOnly() async {
    await batch((b) {
      b.insertAll(
        exercises,
        kSeedExercises.map(
          (e) => ExercisesCompanion.insert(
            name: e.name,
            normalizedName: normalizeText(e.name),
            muscleGroup: e.muscleGroup,
            equipment: e.equipment,
            aliasesJson: Value(jsonEncode(e.aliases)),
            exerciseType: Value(e.exerciseType),
            formMediaUrl: Value(e.formMediaUrl),
          ),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  Future<void> _seedDefaults() async {
    await into(userProfiles).insert(
      const UserProfilesCompanion(
        name: Value('Athlete'),
        heightCm: Value(175.0),
        unitSystem: Value('metric'),
      ),
    );
    await into(nutrientGoals).insert(
      const NutrientGoalsCompanion(
        effectiveDate: Value('2000-01-01'),
        caloriesKcal: Value(2200),
        proteinG: Value(150),
        carbsG: Value(220),
        fatG: Value(70),
        waterMl: Value(3000),
      ),
    );
    await _seedExercisesOnly();
  }

  // ---- Profile & Goals ----
  Stream<UserProfile?> watchProfile() {
    return (select(userProfiles)..limit(1)).watchSingleOrNull();
  }

  Future<UserProfile> getOrCreateProfile() async {
    final existing = await (select(userProfiles)..limit(1)).getSingleOrNull();
    if (existing != null) return existing;
    final id = await into(userProfiles).insert(
      const UserProfilesCompanion(name: Value('Athlete'), heightCm: Value(175)),
    );
    return (select(userProfiles)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<void> updateProfile({
    required String name,
    required double heightCm,
    String? birthDate,
    String? sex,
    String? avatarFileName,
    bool clearAvatar = false,
  }) async {
    final profile = await getOrCreateProfile();
    await (update(userProfiles)..where((t) => t.id.equals(profile.id))).write(
      UserProfilesCompanion(
        name: Value(name.trim().isEmpty ? 'Athlete' : name.trim()),
        heightCm: Value(heightCm),
        birthDate: Value(birthDate),
        sex: Value(sex),
        avatarFileName: clearAvatar
            ? const Value(null)
            : (avatarFileName != null
                ? Value(avatarFileName)
                : const Value.absent()),
      ),
    );
  }

  Stream<NutrientGoal?> watchActiveGoalForDate(String dateKey) {
    return (select(nutrientGoals)
          ..where((t) => t.effectiveDate.isSmallerOrEqualValue(dateKey))
          ..orderBy([
            (t) => OrderingTerm.desc(t.effectiveDate),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<NutrientGoal> getGoalForDate(String dateKey) async {
    final exact = await (select(nutrientGoals)
          ..where((t) => t.effectiveDate.isSmallerOrEqualValue(dateKey))
          ..orderBy([
            (t) => OrderingTerm.desc(t.effectiveDate),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(1))
        .getSingleOrNull();
    if (exact != null) return exact;
    // Never fall back to a goal whose effectiveDate is in the future relative
    // to dateKey — return neutral defaults so historical days are untouched.
    return NutrientGoal(
      id: 0,
      effectiveDate: dateKey,
      caloriesKcal: 2200,
      proteinG: 150,
      carbsG: 220,
      fatG: 70,
      waterMl: 3000,
    );
  }

  Stream<List<NutrientGoal>> watchAllGoals() {
    return (select(nutrientGoals)
          ..orderBy([
            (t) => OrderingTerm.asc(t.effectiveDate),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  Future<List<NutrientGoal>> getAllGoals() {
    return (select(nutrientGoals)
          ..orderBy([
            (t) => OrderingTerm.asc(t.effectiveDate),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  Future<void> saveNutrientGoal({
    required String effectiveDate,
    required double caloriesKcal,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required int waterMl,
  }) async {
    await transaction(() async {
      final earlier = await (select(nutrientGoals)
            ..where((t) => t.effectiveDate.isSmallerThanValue(effectiveDate))
            ..limit(1))
          .getSingleOrNull();
      final existing = await (select(nutrientGoals)
            ..where((t) => t.effectiveDate.equals(effectiveDate))
            ..limit(1))
          .getSingleOrNull();

      if (existing != null) {
        if (earlier == null && effectiveDate != '2000-01-01') {
          // Preserve the old goal as the historical baseline so updating
          // today's goal never rewrites past calendar days.
          await (update(nutrientGoals)..where((t) => t.id.equals(existing.id)))
              .write(
            const NutrientGoalsCompanion(
              effectiveDate: Value('2000-01-01'),
            ),
          );
          await into(nutrientGoals).insert(
            NutrientGoalsCompanion.insert(
              effectiveDate: effectiveDate,
              caloriesKcal: caloriesKcal,
              proteinG: proteinG,
              carbsG: carbsG,
              fatG: fatG,
              waterMl: waterMl,
            ),
          );
        } else {
          await (update(nutrientGoals)..where((t) => t.id.equals(existing.id)))
              .write(
            NutrientGoalsCompanion(
              caloriesKcal: Value(caloriesKcal),
              proteinG: Value(proteinG),
              carbsG: Value(carbsG),
              fatG: Value(fatG),
              waterMl: Value(waterMl),
            ),
          );
        }
      } else {
        await into(nutrientGoals).insert(
          NutrientGoalsCompanion.insert(
            effectiveDate: effectiveDate,
            caloriesKcal: caloriesKcal,
            proteinG: proteinG,
            carbsG: carbsG,
            fatG: fatG,
            waterMl: waterMl,
          ),
        );
      }
    });
  }

  // ---- Food & Cache ----
  Stream<List<FoodLog>> watchFoodForDate(String dateKey) {
    return (select(foodLogs)
          ..where((t) => t.dateKey.equals(dateKey))
          ..orderBy([(t) => OrderingTerm.asc(t.loggedAt)]))
        .watch();
  }

  Stream<List<FoodLog>> watchAllFoodLogs() {
    return (select(foodLogs)..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Stream<List<FoodLog>> watchPendingFoodDrafts() {
    return (select(foodLogs)
          ..where((t) => t.status.equals('pending_parse'))
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Future<int> insertFoodLog(FoodLogsCompanion entry) {
    return into(foodLogs).insert(entry);
  }

  Future<void> updateFoodLog(int id, FoodLogsCompanion companion) async {
    await (update(foodLogs)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<void> deleteFoodLog(int id) async {
    await (delete(foodLogs)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<FoodCache>> watchFoodCache({int limit = 25}) {
    return (select(foodCaches)
          ..orderBy([
            (t) => OrderingTerm.desc(t.useCount),
            (t) => OrderingTerm.desc(t.lastUsedAt),
          ])
          ..limit(limit))
        .watch();
  }

  Future<FoodCache?> findCachedFood(String query) {
    final norm = normalizeText(query);
    return (select(foodCaches)
          ..where((t) => t.normalizedQuery.equals(norm))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> upsertFoodCache({
    required String query,
    required String itemName,
    required String portion,
    required double caloriesKcal,
    required double proteinG,
    required double carbsG,
    required double fatG,
  }) async {
    final norm = normalizeText(query);
    if (norm.isEmpty) return;
    final now = toIsoLocal(DateTime.now());
    final existing = await (select(foodCaches)
          ..where((t) => t.normalizedQuery.equals(norm))
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) {
      await (update(foodCaches)..where((t) => t.id.equals(existing.id))).write(
        FoodCachesCompanion(
          itemName: Value(itemName),
          portion: Value(portion),
          caloriesKcal: Value(caloriesKcal),
          proteinG: Value(proteinG),
          carbsG: Value(carbsG),
          fatG: Value(fatG),
          useCount: Value(existing.useCount + 1),
          lastUsedAt: Value(now),
        ),
      );
    } else {
      await into(foodCaches).insert(
        FoodCachesCompanion.insert(
          normalizedQuery: norm,
          itemName: itemName,
          portion: Value(portion),
          caloriesKcal: caloriesKcal,
          proteinG: proteinG,
          carbsG: carbsG,
          fatG: fatG,
          useCount: const Value(1),
          lastUsedAt: now,
        ),
      );
    }
  }

  // ---- Water ----
  Stream<List<WaterLog>> watchWaterForDate(String dateKey) {
    return (select(waterLogs)
          ..where((t) => t.dateKey.equals(dateKey))
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Stream<List<WaterLog>> watchAllWaterLogs() {
    return select(waterLogs).watch();
  }

  Future<void> addWater({required DateTime when, required int amountMl}) async {
    await into(waterLogs).insert(
      WaterLogsCompanion.insert(
        loggedAt: toIsoLocal(when),
        dateKey: toDateKey(when),
        amountMl: amountMl,
      ),
    );
  }

  Future<void> deleteWaterLog(int id) async {
    await (delete(waterLogs)..where((t) => t.id.equals(id))).go();
  }

  // ---- Exercises ----
  Stream<List<Exercise>> watchExercises() {
    return (select(exercises)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<Exercise>> getAllExercises() {
    return (select(exercises)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
  }

  Future<Exercise> findOrCreateExercise({
    required String name,
    String muscleGroup = 'Other',
    String equipment = 'Other',
    String exerciseType = 'strength',
    List<String> aliases = const [],
    String? formMediaFileName,
    String? formMediaUrl,
  }) async {
    final norm = normalizeText(name);
    final existing = await (select(exercises)
          ..where((t) => t.normalizedName.equals(norm))
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) return existing;
    final cleanName = name.trim().isEmpty ? 'Exercise' : name.trim();
    final cleanUrl = formMediaUrl?.trim();
    final id = await into(exercises).insert(
      ExercisesCompanion.insert(
        name: cleanName,
        normalizedName: norm.isEmpty
            ? 'exercise_${DateTime.now().millisecondsSinceEpoch}'
            : norm,
        muscleGroup: muscleGroup,
        equipment: equipment,
        exerciseType: Value(exerciseType),
        aliasesJson: Value(jsonEncode(aliases)),
        formMediaFileName: Value(formMediaFileName),
        formMediaUrl:
            Value((cleanUrl != null && cleanUrl.isNotEmpty) ? cleanUrl : null),
      ),
    );
    return (select(exercises)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<void> updateExerciseFormMedia({
    required int exerciseId,
    String? formMediaFileName,
    String? formMediaUrl,
    bool clearLocalFile = false,
    bool clearUrl = false,
  }) async {
    final cleanUrl = formMediaUrl?.trim();
    await (update(exercises)..where((t) => t.id.equals(exerciseId))).write(
      ExercisesCompanion(
        formMediaFileName: clearLocalFile
            ? const Value(null)
            : (formMediaFileName != null
                ? Value(formMediaFileName)
                : const Value.absent()),
        formMediaUrl: clearUrl
            ? const Value(null)
            : (formMediaUrl != null
                ? Value(
                    (cleanUrl != null && cleanUrl.isNotEmpty) ? cleanUrl : null,
                  )
                : const Value.absent()),
      ),
    );
  }

  Future<void> deleteExercise(int id) async {
    await (delete(exercises)..where((t) => t.id.equals(id))).go();
  }

  // ---- Workouts & PR Engine ----
  Stream<List<WorkoutSession>> watchWorkoutSessions() {
    return (select(workoutSessions)
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .watch();
  }

  Future<List<WorkoutSessionWithDetails>> getAllWorkoutsWithDetails() async {
    final sessions = await (select(workoutSessions)
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .get();
    final results = <WorkoutSessionWithDetails>[];
    for (final session in sessions) {
      results.add(await getWorkoutSessionDetail(session.id));
    }
    return results;
  }

  Future<WorkoutSessionWithDetails> getWorkoutSessionDetail(int sessionId) async {
    final session = await (select(workoutSessions)
          ..where((t) => t.id.equals(sessionId)))
        .getSingle();
    final entries = await (select(workoutEntries)
          ..where((t) => t.sessionId.equals(sessionId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .get();
    final exerciseList = await getAllExercises();
    final exerciseMap = {for (final e in exerciseList) e.id: e};

    final entryDetails = <WorkoutEntryWithSets>[];
    for (final entry in entries) {
      final sets = await (select(workoutSets)
            ..where((t) => t.entryId.equals(entry.id))
            ..orderBy([(t) => OrderingTerm.asc(t.setNumber)]))
          .get();
      final ex = exerciseMap[entry.exerciseId];
      if (ex != null) {
        entryDetails.add(WorkoutEntryWithSets(
          entry: entry,
          exercise: ex,
          sets: sets,
        ));
      }
    }
    return WorkoutSessionWithDetails(session: session, entries: entryDetails);
  }

  Future<int> saveCompleteWorkout({
    int? existingSessionId,
    required String title,
    required DateTime startedAt,
    required List<WorkoutEntryInput> entries,
    int? templateId,
    String rawTranscript = '',
    String status = 'confirmed',
    String notes = '',
    double? estimatedCaloriesKcal,
    String caloriesRange = '',
    double? workoutRating,
    String workoutFeedback = '',
  }) async {
    return transaction(() async {
      final dateKey = toDateKey(startedAt);
      final iso = toIsoLocal(startedAt);
      int sessionId;

      if (existingSessionId != null) {
        sessionId = existingSessionId;
        await (update(workoutSessions)..where((t) => t.id.equals(sessionId)))
            .write(
          WorkoutSessionsCompanion(
            title: Value(title),
            startedAt: Value(iso),
            dateKey: Value(dateKey),
            endedAt: Value(iso),
            templateId: Value(templateId),
            rawTranscript: Value(rawTranscript),
            status: Value(status),
            notes: Value(notes),
            estimatedCaloriesKcal: Value(estimatedCaloriesKcal),
            caloriesRange: Value(caloriesRange),
            workoutRating: Value(workoutRating),
            workoutFeedback: Value(workoutFeedback),
          ),
        );
        await (delete(workoutEntries)
              ..where((t) => t.sessionId.equals(sessionId)))
            .go();
      } else {
        sessionId = await into(workoutSessions).insert(
          WorkoutSessionsCompanion.insert(
            title: title,
            startedAt: iso,
            dateKey: dateKey,
            endedAt: Value(iso),
            templateId: Value(templateId),
            rawTranscript: Value(rawTranscript),
            status: Value(status),
            notes: Value(notes),
            estimatedCaloriesKcal: Value(estimatedCaloriesKcal),
            caloriesRange: Value(caloriesRange),
            workoutRating: Value(workoutRating),
            workoutFeedback: Value(workoutFeedback),
          ),
        );
      }

      final touchedExerciseIds = <int>{};
      for (var i = 0; i < entries.length; i++) {
        final input = entries[i];
        touchedExerciseIds.add(input.exerciseId);
        final entryId = await into(workoutEntries).insert(
          WorkoutEntriesCompanion.insert(
            sessionId: sessionId,
            exerciseId: input.exerciseId,
            orderIndex: i,
            notes: Value(input.notes),
          ),
        );
        for (var j = 0; j < input.sets.length; j++) {
          final s = input.sets[j];
          final e1rm = estimate1Rm(
            weightKg: s.weightKg,
            reps: s.reps,
            isWarmup: s.isWarmup,
          );
          await into(workoutSets).insert(
            WorkoutSetsCompanion.insert(
              entryId: entryId,
              setNumber: j + 1,
              reps: s.reps,
              weightKg: s.weightKg,
              isWarmup: Value(s.isWarmup),
              isPr: const Value(false),
              estimated1Rm: Value(e1rm),
              durationSeconds: Value(s.durationSeconds),
              distanceMeters: Value(s.distanceMeters),
              caloriesKcal: Value(s.caloriesKcal),
              intensityNote: Value(s.intensityNote),
            ),
          );
        }
      }

      for (final exId in touchedExerciseIds) {
        await recomputePrsForExercise(exId);
      }
      return sessionId;
    });
  }

  Future<void> deleteWorkoutSession(int sessionId) async {
    final entries = await (select(workoutEntries)
          ..where((t) => t.sessionId.equals(sessionId)))
        .get();
    final touchedIds = entries.map((e) => e.exerciseId).toSet();
    await (delete(workoutSessions)..where((t) => t.id.equals(sessionId))).go();
    for (final exId in touchedIds) {
      await recomputePrsForExercise(exId);
    }
  }

  Future<void> recomputePrsForExercise(int exerciseId) async {
    final query = select(workoutSets).join([
      innerJoin(workoutEntries, workoutEntries.id.equalsExp(workoutSets.entryId)),
      innerJoin(
        workoutSessions,
        workoutSessions.id.equalsExp(workoutEntries.sessionId),
      ),
    ])
      ..where(
        workoutEntries.exerciseId.equals(exerciseId) &
            workoutSessions.status.equals('confirmed'),
      )
      ..orderBy([
        OrderingTerm.asc(workoutSessions.startedAt),
        OrderingTerm.asc(workoutEntries.orderIndex),
        OrderingTerm.asc(workoutSets.setNumber),
      ]);

    final rows = await query.get();
    double bestWeight = 0;
    double best1Rm = 0;
    double bestVol = 0;

    for (final row in rows) {
      final s = row.readTable(workoutSets);
      bool isPr = false;
      final e1rm = estimate1Rm(
        weightKg: s.weightKg,
        reps: s.reps,
        isWarmup: s.isWarmup,
      );
      final vol = calculateSetVolume(
        weightKg: s.weightKg,
        reps: s.reps,
        isWarmup: s.isWarmup,
      );

      if (!s.isWarmup && s.reps > 0 && s.weightKg > 0) {
        if (s.weightKg > bestWeight || e1rm > best1Rm || vol > bestVol) {
          isPr = true;
        }
        if (s.weightKg > bestWeight) bestWeight = s.weightKg;
        if (e1rm > best1Rm) best1Rm = e1rm;
        if (vol > bestVol) bestVol = vol;
      }

      if (s.isPr != isPr || (s.estimated1Rm - e1rm).abs() > 0.01) {
        await (update(workoutSets)..where((t) => t.id.equals(s.id))).write(
          WorkoutSetsCompanion(
            isPr: Value(isPr),
            estimated1Rm: Value(e1rm),
          ),
        );
      }
    }
  }

  Future<ExerciseStats> getExerciseStats(int exerciseId) async {
    final query = select(workoutSets).join([
      innerJoin(workoutEntries, workoutEntries.id.equalsExp(workoutSets.entryId)),
      innerJoin(
        workoutSessions,
        workoutSessions.id.equalsExp(workoutEntries.sessionId),
      ),
    ])
      ..where(
        workoutEntries.exerciseId.equals(exerciseId) &
            workoutSessions.status.equals('confirmed'),
      )
      ..orderBy([OrderingTerm.asc(workoutSessions.startedAt)]);

    final rows = await query.get();
    double bestWeight = 0;
    double best1Rm = 0;
    double bestSetVolume = 0;
    int bestDuration = 0;
    int totalDuration = 0;
    double bestDistance = 0;
    double totalDistance = 0;
    double bestCalories = 0;
    double totalCalories = 0;
    int bestReps = 0;
    int totalReps = 0;
    final sessionIds = <int>{};
    final historyByDate = <String, ExerciseHistoryPoint>{};

    for (final row in rows) {
      final s = row.readTable(workoutSets);
      final session = row.readTable(workoutSessions);
      sessionIds.add(session.id);

      final dur = s.durationSeconds ?? 0;
      final dist = s.distanceMeters ?? 0;
      final kcal = s.caloriesKcal ?? 0;

      if (dur > bestDuration) bestDuration = dur;
      totalDuration += dur;
      if (dist > bestDistance) bestDistance = dist;
      totalDistance += dist;
      if (kcal > bestCalories) bestCalories = kcal;
      totalCalories += kcal;

      double vol = 0;
      double e1rm = 0;
      if (!s.isWarmup && s.reps > 0) {
        if (s.reps > bestReps) bestReps = s.reps;
        totalReps += s.reps;
        vol = s.weightKg * s.reps;
        e1rm = estimate1Rm(weightKg: s.weightKg, reps: s.reps);
        if (s.weightKg > bestWeight) bestWeight = s.weightKg;
        if (e1rm > best1Rm) best1Rm = e1rm;
        if (vol > bestSetVolume) bestSetVolume = vol;
      }

      final existing = historyByDate[session.dateKey];
      if (existing == null) {
        historyByDate[session.dateKey] = ExerciseHistoryPoint(
          dateKey: session.dateKey,
          sessionId: session.id,
          bestWeightKg: s.weightKg,
          best1Rm: e1rm,
          totalVolume: vol,
          durationSeconds: dur,
          distanceMeters: dist,
          caloriesKcal: kcal,
          bestReps: s.isWarmup ? 0 : s.reps,
        );
      } else {
        historyByDate[session.dateKey] = ExerciseHistoryPoint(
          dateKey: session.dateKey,
          sessionId: session.id,
          bestWeightKg: s.weightKg > existing.bestWeightKg
              ? s.weightKg
              : existing.bestWeightKg,
          best1Rm: e1rm > existing.best1Rm ? e1rm : existing.best1Rm,
          totalVolume: existing.totalVolume + vol,
          durationSeconds: existing.durationSeconds + dur,
          distanceMeters: existing.distanceMeters + dist,
          caloriesKcal: existing.caloriesKcal + kcal,
          bestReps: (!s.isWarmup && s.reps > existing.bestReps)
              ? s.reps
              : existing.bestReps,
        );
      }
    }

    final points = historyByDate.values.toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return ExerciseStats(
      sessionsCount: sessionIds.length,
      bestWeightKg: bestWeight,
      best1Rm: best1Rm,
      bestSetVolume: bestSetVolume,
      bestDurationSeconds: bestDuration,
      totalDurationSeconds: totalDuration,
      bestDistanceMeters: bestDistance,
      totalDistanceMeters: totalDistance,
      bestCaloriesKcal: bestCalories,
      totalCaloriesKcal: totalCalories,
      bestReps: bestReps,
      totalReps: totalReps,
      history: points,
    );
  }

  // ---- Templates ----
  Stream<List<WorkoutTemplate>> watchTemplates() {
    return (select(workoutTemplates)..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<TemplateExerciseWithName>> getTemplateExercises(int templateId) async {
    final rows = await (select(templateExercises).join([
      innerJoin(exercises, exercises.id.equalsExp(templateExercises.exerciseId)),
    ])
          ..where(templateExercises.templateId.equals(templateId))
          ..orderBy([OrderingTerm.asc(templateExercises.orderIndex)]))
        .get();
    return rows
        .map(
          (r) => TemplateExerciseWithName(
            item: r.readTable(templateExercises),
            exercise: r.readTable(exercises),
          ),
        )
        .toList();
  }

  Future<int> saveTemplate({
    int? existingId,
    required String name,
    String description = '',
    required List<TemplateExerciseInput> items,
  }) {
    return transaction(() async {
      int templateId;
      if (existingId != null) {
        templateId = existingId;
        await (update(workoutTemplates)..where((t) => t.id.equals(templateId)))
            .write(
          WorkoutTemplatesCompanion(
            name: Value(name),
            description: Value(description),
          ),
        );
        await (delete(templateExercises)
              ..where((t) => t.templateId.equals(templateId)))
            .go();
      } else {
        templateId = await into(workoutTemplates).insert(
          WorkoutTemplatesCompanion.insert(
            name: name,
            description: Value(description),
            createdAt: toIsoLocal(DateTime.now()),
          ),
        );
      }
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        await into(templateExercises).insert(
          TemplateExercisesCompanion.insert(
            templateId: templateId,
            exerciseId: item.exerciseId,
            orderIndex: i,
            targetSets: Value(item.targetSets),
            targetReps: Value(item.targetReps),
            targetWeightKg: Value(item.targetWeightKg),
          ),
        );
      }
      return templateId;
    });
  }

  Future<void> deleteTemplate(int id) async {
    await (delete(workoutTemplates)..where((t) => t.id.equals(id))).go();
  }

  // ---- Body Comp & Attachments ----
  Stream<List<BodyCompLog>> watchBodyCompLogs() {
    return (select(bodyCompLogs)
          ..orderBy([(t) => OrderingTerm.desc(t.measuredAt)]))
        .watch();
  }

  Future<List<BodyAttachment>> getAttachmentsForLog(int logId) {
    return (select(bodyAttachments)
          ..where((t) => t.bodyCompLogId.equals(logId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<int> insertBodyCompLog(BodyCompLogsCompanion entry) {
    return into(bodyCompLogs).insert(entry);
  }

  Future<void> deleteBodyCompLog(int id) async {
    await (delete(bodyCompLogs)..where((t) => t.id.equals(id))).go();
  }

  Future<void> addBodyAttachment({
    required int logId,
    required String fileName,
    required String attachmentType,
    String caption = '',
  }) async {
    await into(bodyAttachments).insert(
      BodyAttachmentsCompanion.insert(
        bodyCompLogId: logId,
        fileName: fileName,
        attachmentType: attachmentType,
        caption: Value(caption),
        createdAt: toIsoLocal(DateTime.now()),
      ),
    );
  }

  Future<void> deleteBodyAttachment(int id) async {
    await (delete(bodyAttachments)..where((t) => t.id.equals(id))).go();
  }

  // ---- Backup Helpers ----
  Future<Map<String, dynamic>> exportAllTablesAsJson() async {
    return {
      'schema_version': schemaVersion,
      'exported_at': toIsoLocal(DateTime.now()),
      'app': 'macromotion',
      'tables': {
        'user_profile': (await select(userProfiles).get()).map((e) => e.toJson()).toList(),
        'nutrient_goals': (await select(nutrientGoals).get()).map((e) => e.toJson()).toList(),
        'food_logs': (await select(foodLogs).get()).map((e) => e.toJson()).toList(),
        'food_cache': (await select(foodCaches).get()).map((e) => e.toJson()).toList(),
        'water_logs': (await select(waterLogs).get()).map((e) => e.toJson()).toList(),
        'exercises': (await select(exercises).get()).map((e) => e.toJson()).toList(),
        'workout_templates': (await select(workoutTemplates).get()).map((e) => e.toJson()).toList(),
        'template_exercises': (await select(templateExercises).get()).map((e) => e.toJson()).toList(),
        'workout_sessions': (await select(workoutSessions).get()).map((e) => e.toJson()).toList(),
        'workout_entries': (await select(workoutEntries).get()).map((e) => e.toJson()).toList(),
        'workout_sets': (await select(workoutSets).get()).map((e) => e.toJson()).toList(),
        'body_comp_logs': (await select(bodyCompLogs).get()).map((e) => e.toJson()).toList(),
        'body_attachments': (await select(bodyAttachments).get()).map((e) => e.toJson()).toList(),
      },
    };
  }

  Future<void> restoreAllTablesFromJson(Map<String, dynamic> payload) async {
    final tables = payload['tables'];
    if (tables is! Map) {
      throw const FormatException('Backup JSON is missing "tables".');
    }
    List<Map<String, dynamic>> rowsOf(String key) {
      final raw = tables[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    await transaction(() async {
      // Delete children before parents to satisfy foreign keys.
      await delete(bodyAttachments).go();
      await delete(bodyCompLogs).go();
      await delete(workoutSets).go();
      await delete(workoutEntries).go();
      await delete(workoutSessions).go();
      await delete(templateExercises).go();
      await delete(workoutTemplates).go();
      await delete(exercises).go();
      await delete(waterLogs).go();
      await delete(foodCaches).go();
      await delete(foodLogs).go();
      await delete(nutrientGoals).go();
      await delete(userProfiles).go();

      for (final r in rowsOf('user_profile')) {
        await into(userProfiles).insert(UserProfile.fromJson(r));
      }
      for (final r in rowsOf('nutrient_goals')) {
        await into(nutrientGoals).insert(NutrientGoal.fromJson(r));
      }
      for (final r in rowsOf('food_logs')) {
        await into(foodLogs).insert(FoodLog.fromJson(r));
      }
      for (final r in rowsOf('food_cache')) {
        await into(foodCaches).insert(FoodCache.fromJson(r));
      }
      for (final r in rowsOf('water_logs')) {
        await into(waterLogs).insert(WaterLog.fromJson(r));
      }
      for (final r in rowsOf('exercises')) {
        await into(exercises).insert(Exercise.fromJson(r));
      }
      for (final r in rowsOf('workout_templates')) {
        await into(workoutTemplates).insert(WorkoutTemplate.fromJson(r));
      }
      for (final r in rowsOf('template_exercises')) {
        await into(templateExercises).insert(TemplateExercise.fromJson(r));
      }
      for (final r in rowsOf('workout_sessions')) {
        await into(workoutSessions).insert(WorkoutSession.fromJson(r));
      }
      for (final r in rowsOf('workout_entries')) {
        await into(workoutEntries).insert(WorkoutEntry.fromJson(r));
      }
      for (final r in rowsOf('workout_sets')) {
        await into(workoutSets).insert(WorkoutSet.fromJson(r));
      }
      for (final r in rowsOf('body_comp_logs')) {
        await into(bodyCompLogs).insert(BodyCompLog.fromJson(r));
      }
      for (final r in rowsOf('body_attachments')) {
        await into(bodyAttachments).insert(BodyAttachment.fromJson(r));
      }
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'macromotion.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

// ---- Helper DTOs ----
class WorkoutSetInput {
  const WorkoutSetInput({
    required this.reps,
    required this.weightKg,
    this.isWarmup = false,
    this.durationSeconds,
    this.distanceMeters,
    this.caloriesKcal,
    this.intensityNote = '',
  });

  final int reps;
  final double weightKg;
  final bool isWarmup;
  final int? durationSeconds;
  final double? distanceMeters;
  final double? caloriesKcal;
  final String intensityNote;
}

class WorkoutEntryInput {
  const WorkoutEntryInput({
    required this.exerciseId,
    required this.sets,
    this.notes = '',
  });

  final int exerciseId;
  final List<WorkoutSetInput> sets;
  final String notes;
}

class WorkoutEntryWithSets {
  const WorkoutEntryWithSets({
    required this.entry,
    required this.exercise,
    required this.sets,
  });

  final WorkoutEntry entry;
  final Exercise exercise;
  final List<WorkoutSet> sets;

  double get totalVolume => sets.fold(
        0,
        (sum, s) =>
            sum +
            calculateSetVolume(
              weightKg: s.weightKg,
              reps: s.reps,
              isWarmup: s.isWarmup,
            ),
      );
  int get totalDurationSeconds =>
      sets.fold(0, (sum, s) => sum + (s.durationSeconds ?? 0));
  double get totalDistanceMeters =>
      sets.fold(0, (sum, s) => sum + (s.distanceMeters ?? 0));
  double get totalCalories =>
      sets.fold(0, (sum, s) => sum + (s.caloriesKcal ?? 0));
  int get prCount => sets.where((s) => s.isPr).length;
}

class WorkoutSessionWithDetails {
  const WorkoutSessionWithDetails({
    required this.session,
    required this.entries,
  });

  final WorkoutSession session;
  final List<WorkoutEntryWithSets> entries;

  int get totalSets => entries.fold(0, (sum, e) => sum + e.sets.length);
  double get totalVolume => entries.fold(0, (sum, e) => sum + e.totalVolume);
  int get totalDurationSeconds =>
      entries.fold(0, (sum, e) => sum + e.totalDurationSeconds);
  double get totalDistanceMeters =>
      entries.fold(0, (sum, e) => sum + e.totalDistanceMeters);
  double get totalCalories =>
      session.estimatedCaloriesKcal ??
      entries.fold(0, (sum, e) => sum + e.totalCalories);
  int get totalPrs => entries.fold(0, (sum, e) => sum + e.prCount);
}

class TemplateExerciseInput {
  const TemplateExerciseInput({
    required this.exerciseId,
    required this.targetSets,
    required this.targetReps,
    this.targetWeightKg = 0,
  });

  final int exerciseId;
  final int targetSets;
  final int targetReps;
  final double targetWeightKg;
}

class TemplateExerciseWithName {
  const TemplateExerciseWithName({
    required this.item,
    required this.exercise,
  });

  final TemplateExercise item;
  final Exercise exercise;
}

class ExerciseHistoryPoint {
  const ExerciseHistoryPoint({
    required this.dateKey,
    required this.sessionId,
    required this.bestWeightKg,
    required this.best1Rm,
    required this.totalVolume,
    this.durationSeconds = 0,
    this.distanceMeters = 0,
    this.caloriesKcal = 0,
    this.bestReps = 0,
  });

  final String dateKey;
  final int sessionId;
  final double bestWeightKg;
  final double best1Rm;
  final double totalVolume;
  final int durationSeconds;
  final double distanceMeters;
  final double caloriesKcal;
  final int bestReps;
}

class ExerciseStats {
  const ExerciseStats({
    required this.sessionsCount,
    required this.bestWeightKg,
    required this.best1Rm,
    required this.bestSetVolume,
    required this.bestDurationSeconds,
    required this.totalDurationSeconds,
    required this.bestDistanceMeters,
    required this.totalDistanceMeters,
    required this.bestCaloriesKcal,
    required this.totalCaloriesKcal,
    required this.bestReps,
    required this.totalReps,
    required this.history,
  });

  final int sessionsCount;
  final double bestWeightKg;
  final double best1Rm;
  final double bestSetVolume;
  final int bestDurationSeconds;
  final int totalDurationSeconds;
  final double bestDistanceMeters;
  final double totalDistanceMeters;
  final double bestCaloriesKcal;
  final double totalCaloriesKcal;
  final int bestReps;
  final int totalReps;
  final List<ExerciseHistoryPoint> history;
}
