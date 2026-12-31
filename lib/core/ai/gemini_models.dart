double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

class ParsedMealItem {
  const ParsedMealItem({
    required this.itemName,
    required this.portion,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.confidence = 'medium',
    this.notes = '',
  });

  factory ParsedMealItem.fromJson(Map<String, dynamic> json) {
    return ParsedMealItem(
      itemName: (json['item_name'] ?? json['name'] ?? 'Food item').toString().trim(),
      portion: (json['portion'] ?? '1 serving').toString().trim(),
      caloriesKcal: _asDouble(json['calories_kcal']).clamp(0, 10000),
      proteinG: _asDouble(json['protein_g']).clamp(0, 1000),
      carbsG: _asDouble(json['carbs_g']).clamp(0, 1000),
      fatG: _asDouble(json['fat_g']).clamp(0, 1000),
      confidence: (json['confidence'] ?? 'medium').toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }

  final String itemName;
  final String portion;
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String confidence;
  final String notes;

  ParsedMealItem copyWith({
    String? itemName,
    String? portion,
    double? caloriesKcal,
    double? proteinG,
    double? carbsG,
    double? fatG,
    String? notes,
  }) {
    return ParsedMealItem(
      itemName: itemName ?? this.itemName,
      portion: portion ?? this.portion,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
      proteinG: proteinG ?? this.proteinG,
      carbsG: carbsG ?? this.carbsG,
      fatG: fatG ?? this.fatG,
      confidence: confidence,
      notes: notes ?? this.notes,
    );
  }
}

class ParsedMealResult {
  const ParsedMealResult({
    required this.items,
    this.assumptions = '',
  });

  factory ParsedMealResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <ParsedMealItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map<String, dynamic>) {
          items.add(ParsedMealItem.fromJson(raw));
        } else if (raw is Map) {
          items.add(ParsedMealItem.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return ParsedMealResult(
      items: items,
      assumptions: (json['assumptions'] ?? '').toString(),
    );
  }

  final List<ParsedMealItem> items;
  final String assumptions;

  double get totalCalories =>
      items.fold(0, (sum, item) => sum + item.caloriesKcal);
  double get totalProtein => items.fold(0, (sum, item) => sum + item.proteinG);
  double get totalCarbs => items.fold(0, (sum, item) => sum + item.carbsG);
  double get totalFat => items.fold(0, (sum, item) => sum + item.fatG);
}

double? _asNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) {
    final d = value.toDouble();
    return d >= 0 ? d : null;
  }
  if (value is String) {
    final d = double.tryParse(value.trim());
    return (d != null && d >= 0) ? d : null;
  }
  return null;
}

int? _asNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value >= 0 ? value : null;
  if (value is num) {
    final i = value.round();
    return i >= 0 ? i : null;
  }
  if (value is String) {
    final i = int.tryParse(value.trim());
    return (i != null && i >= 0) ? i : null;
  }
  return null;
}

class ParsedSetDraft {
  const ParsedSetDraft({
    this.reps = 0,
    this.weightKg = 0,
    this.isWarmup = false,
    this.durationSeconds,
    this.distanceMeters,
    this.caloriesKcal,
    this.intensityNote = '',
  });

  factory ParsedSetDraft.fromJson(Map<String, dynamic> json) {
    return ParsedSetDraft(
      reps: _asInt(json['reps'], 0).clamp(0, 500),
      weightKg: _asDouble(json['weight_kg'], 0).clamp(0, 1500),
      isWarmup: json['is_warmup'] == true,
      durationSeconds: _asNullableInt(json['duration_seconds']),
      distanceMeters: _asNullableDouble(json['distance_meters']),
      caloriesKcal: _asNullableDouble(json['calories_kcal']),
      intensityNote: (json['intensity_note'] ?? '').toString().trim(),
    );
  }

  final int reps;
  final double weightKg;
  final bool isWarmup;
  final int? durationSeconds;
  final double? distanceMeters;
  final double? caloriesKcal;
  final String intensityNote;

  ParsedSetDraft copyWith({
    int? reps,
    double? weightKg,
    bool? isWarmup,
    int? durationSeconds,
    double? distanceMeters,
    double? caloriesKcal,
    String? intensityNote,
  }) {
    return ParsedSetDraft(
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      isWarmup: isWarmup ?? this.isWarmup,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
      intensityNote: intensityNote ?? this.intensityNote,
    );
  }
}

class ParsedExerciseDraft {
  const ParsedExerciseDraft({
    required this.rawName,
    required this.canonicalName,
    required this.sets,
    this.matchedExerciseId,
    this.exerciseType = 'strength',
    this.notes = '',
  });

  factory ParsedExerciseDraft.fromJson(Map<String, dynamic> json) {
    final rawSets = json['sets'];
    final sets = <ParsedSetDraft>[];
    if (rawSets is List) {
      for (final s in rawSets) {
        if (s is Map<String, dynamic>) {
          sets.add(ParsedSetDraft.fromJson(s));
        } else if (s is Map) {
          sets.add(ParsedSetDraft.fromJson(Map<String, dynamic>.from(s)));
        }
      }
    }
    final rawId = json['matched_exercise_id'];
    final matchedId = rawId is num ? rawId.toInt() : null;
    final rawName = (json['raw_name'] ?? json['canonical_name'] ?? 'Exercise')
        .toString()
        .trim();
    final canonicalName = (json['canonical_name'] ?? rawName).toString().trim();
    final rawType = (json['exercise_type'] ?? 'strength').toString().trim();
    const validTypes = {'strength', 'cardio', 'bodyweight', 'mobility'};
    return ParsedExerciseDraft(
      rawName: rawName,
      canonicalName: canonicalName,
      matchedExerciseId: matchedId,
      exerciseType: validTypes.contains(rawType) ? rawType : 'strength',
      notes: (json['notes'] ?? '').toString(),
      sets: sets.isEmpty
          ? [const ParsedSetDraft(intensityNote: 'Completed')]
          : sets,
    );
  }

  final String rawName;
  final String canonicalName;
  final int? matchedExerciseId;
  final String exerciseType;
  final String notes;
  final List<ParsedSetDraft> sets;

  ParsedExerciseDraft copyWith({
    String? canonicalName,
    int? matchedExerciseId,
    bool clearMatchedId = false,
    String? exerciseType,
    String? notes,
    List<ParsedSetDraft>? sets,
  }) {
    return ParsedExerciseDraft(
      rawName: rawName,
      canonicalName: canonicalName ?? this.canonicalName,
      matchedExerciseId:
          clearMatchedId ? null : (matchedExerciseId ?? this.matchedExerciseId),
      exerciseType: exerciseType ?? this.exerciseType,
      notes: notes ?? this.notes,
      sets: sets ?? this.sets,
    );
  }
}

class ParsedWorkoutResult {
  const ParsedWorkoutResult({
    required this.sessionTitle,
    required this.exercises,
    this.sessionNotes = '',
    this.estimatedCaloriesKcal,
    this.caloriesRange = '',
    this.workoutRating,
    this.workoutFeedback = '',
    this.ambiguities = const [],
  });

  factory ParsedWorkoutResult.fromJson(Map<String, dynamic> json) {
    final rawExercises = json['exercises'];
    final exercises = <ParsedExerciseDraft>[];
    if (rawExercises is List) {
      for (final e in rawExercises) {
        if (e is Map<String, dynamic>) {
          exercises.add(ParsedExerciseDraft.fromJson(e));
        } else if (e is Map) {
          exercises.add(
            ParsedExerciseDraft.fromJson(Map<String, dynamic>.from(e)),
          );
        }
      }
    }
    final rawAmb = json['ambiguities'];
    final ambiguities = rawAmb is List
        ? rawAmb
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];
    final rating = _asNullableDouble(json['workout_rating']);
    return ParsedWorkoutResult(
      sessionTitle: (json['session_title'] ?? 'Workout').toString().trim(),
      exercises: exercises,
      sessionNotes: (json['session_notes'] ?? '').toString().trim(),
      estimatedCaloriesKcal: _asNullableDouble(json['estimated_calories_kcal']),
      caloriesRange: (json['calories_range'] ?? '').toString().trim(),
      workoutRating: rating?.clamp(1.0, 10.0),
      workoutFeedback: (json['workout_feedback'] ?? '').toString().trim(),
      ambiguities: ambiguities,
    );
  }

  final String sessionTitle;
  final List<ParsedExerciseDraft> exercises;
  final String sessionNotes;
  final double? estimatedCaloriesKcal;
  final String caloriesRange;
  final double? workoutRating;
  final String workoutFeedback;
  final List<String> ambiguities;
}

class ParsedInBodyResult {
  const ParsedInBodyResult({
    this.weightKg,
    this.heightCm,
    this.bodyFatPct,
    this.skeletalMuscleKg,
    this.visceralFatLevel,
    this.bmrKcal,
    this.bodyWaterPct,
    this.measuredDate,
    this.notes = '',
  });

  factory ParsedInBodyResult.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['measured_date'] ?? '').toString().trim();
    final validDate =
        RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate) ? rawDate : null;
    return ParsedInBodyResult(
      weightKg: _asNullableDouble(json['weight_kg']),
      heightCm: _asNullableDouble(json['height_cm']),
      bodyFatPct: _asNullableDouble(json['body_fat_pct']),
      skeletalMuscleKg: _asNullableDouble(json['skeletal_muscle_kg']),
      visceralFatLevel: _asNullableDouble(json['visceral_fat_level']),
      bmrKcal: _asNullableDouble(json['bmr_kcal']),
      bodyWaterPct: _asNullableDouble(json['body_water_pct']),
      measuredDate: validDate,
      notes: (json['notes'] ?? '').toString().trim(),
    );
  }

  final double? weightKg;
  final double? heightCm;
  final double? bodyFatPct;
  final double? skeletalMuscleKg;
  final double? visceralFatLevel;
  final double? bmrKcal;
  final double? bodyWaterPct;
  final String? measuredDate;
  final String notes;

  bool get hasAnyMetric =>
      weightKg != null ||
      heightCm != null ||
      bodyFatPct != null ||
      skeletalMuscleKg != null ||
      visceralFatLevel != null ||
      bmrKcal != null ||
      bodyWaterPct != null;
}
