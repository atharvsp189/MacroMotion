import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:macromotion/core/ai/gemini_client.dart';
import 'package:macromotion/core/ai/gemini_models.dart';
import 'package:macromotion/core/memory/memory_service.dart';
import 'package:macromotion/core/units/metrics.dart';

void main() {
  group('metrics calculations', () {
    test('BMI and category', () {
      final bmi = calculateBmi(weightKg: 75, heightCm: 175);
      expect(bmi, closeTo(24.49, 0.05));
      expect(bmiCategory(bmi), 'Normal');
      expect(bmiCategory(17.2), 'Underweight');
      expect(bmiCategory(27.5), 'Overweight');
      expect(bmiCategory(32.0), 'Obese');
    });

    test('Epley 1RM and volume exclude warmups', () {
      expect(estimate1Rm(weightKg: 100, reps: 1), 100);
      expect(estimate1Rm(weightKg: 60, reps: 10), closeTo(80, 0.01));
      expect(estimate1Rm(weightKg: 60, reps: 10, isWarmup: true), 0);

      expect(calculateSetVolume(weightKg: 60, reps: 8), 480);
      expect(calculateSetVolume(weightKg: 60, reps: 8, isWarmup: true), 0);
    });

    test('lbs to kg conversion', () {
      expect(lbsToKg(135), closeTo(61.23, 0.05));
    });

    test('exercise alias matching finds canonical lift', () {
      const catalog = [
        MatchableExercise(
          id: 1,
          name: 'Barbell Bench Press',
          normalizedName: 'barbell bench press',
          aliases: ['bench press', 'bench', 'flat bench'],
        ),
        MatchableExercise(
          id: 2,
          name: 'Romanian Deadlift',
          normalizedName: 'romanian deadlift',
          aliases: ['rdl', 'stiff leg deadlift'],
        ),
      ];
      expect(matchExerciseByName('flat bench', catalog)?.id, 1);
      expect(matchExerciseByName('RDL', catalog)?.id, 2);
      expect(matchExerciseByName('Bench', catalog)?.id, 1);
      expect(matchExerciseByName('underwater basket weave', catalog), isNull);
    });

    test('formatShortRelativeDate shows Today, Yesterday, or date', () {
      final ref = DateTime(2026, 12, 31);
      expect(formatShortRelativeDate(DateTime(2026, 12, 31), reference: ref), 'Today');
      expect(formatShortRelativeDate(DateTime(2026, 12, 30), reference: ref), 'Yesterday');
      expect(formatShortRelativeDate(DateTime(2026, 12, 15), reference: ref), 'Dec 15');
      expect(formatShortRelativeDate(DateTime(2025, 11, 2), reference: ref), 'Nov 2, 2025');
    });

    test('CSV encoding escapes commas and quotes', () {
      final csv = encodeCsv([
        ['food', 'notes'],
        ['eggs, toast', 'said "yummy"'],
      ]);
      expect(csv, 'food,notes\n"eggs, toast","said ""yummy"""');
    });
  });

  group('Gemini JSON parsing', () {
    test('extractJsonPayload strips markdown fences', () {
      final responseBody = jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': '```json\n{"ok": true}\n```'},
              ],
            },
          },
        ],
      });
      final map = GeminiClient.extractJsonPayload(responseBody);
      expect(map['ok'], isTrue);
    });

    test('mimeTypeForAudioPath maps common audio extensions', () {
      expect(GeminiClient.mimeTypeForAudioPath('/tmp/a.m4a'), 'audio/mp4');
      expect(GeminiClient.mimeTypeForAudioPath('/tmp/a.wav'), 'audio/wav');
      expect(GeminiClient.mimeTypeForAudioPath('/tmp/a.mp3'), 'audio/mp3');
      expect(GeminiClient.mimeTypeForAudioPath('/tmp/a.ogg'), 'audio/ogg');
    });

    test('mimeTypeForImagePath maps common image extensions', () {
      expect(GeminiClient.mimeTypeForImagePath('/tmp/meal.jpg'), 'image/jpeg');
      expect(GeminiClient.mimeTypeForImagePath('/tmp/meal.png'), 'image/png');
      expect(GeminiClient.mimeTypeForImagePath('/tmp/meal.webp'), 'image/webp');
      expect(GeminiClient.mimeTypeForImagePath('/tmp/meal.heic'), 'image/heic');
    });

    test('ParsedMealResult computes totals cleanly', () {
      final res = ParsedMealResult.fromJson({
        'items': [
          {
            'item_name': 'Boiled eggs',
            'portion': '2 large',
            'calories_kcal': 155,
            'protein_g': 12.6,
            'carbs_g': 1.1,
            'fat_g': 10.6,
          },
          {
            'item_name': 'Toast',
            'portion': '1 slice',
            'calories_kcal': 80,
            'protein_g': 3.0,
            'carbs_g': 14.0,
            'fat_g': 1.0,
          },
        ],
        'assumptions': 'Standard large eggs.',
      });
      expect(res.items.length, 2);
      expect(res.totalCalories, closeTo(235, 0.01));
      expect(res.totalProtein, closeTo(15.6, 0.01));
    });

    test('duration and distance formatting and parsing', () {
      expect(formatDuration(900), '15m');
      expect(formatDuration(258), '4:18');
      expect(parseDurationSeconds('4:18'), 258);
      expect(parseDurationSeconds('15 min'), 900);
      expect(formatDistance(1000), '1 km');
      expect(formatDistance(500), '500 m');
    });

    test('ParsedWorkoutResult handles cardio, calories, and rating', () {
      final res = ParsedWorkoutResult.fromJson({
        'session_title': 'Cardio Workout',
        'estimated_calories_kcal': 230,
        'calories_range': '202-252 kcal',
        'workout_rating': 8.2,
        'workout_feedback': 'Strong mixed erg session.',
        'exercises': [
          {
            'raw_name': 'rowing',
            'matched_exercise_id': 40,
            'canonical_name': 'Rowing Machine',
            'exercise_type': 'cardio',
            'sets': [
              {
                'reps': 0,
                'weight_kg': 0,
                'duration_seconds': 258,
                'distance_meters': 1000,
                'calories_kcal': 42,
                'intensity_note': 'Completed',
              },
            ],
          },
        ],
      });
      expect(res.estimatedCaloriesKcal, 230);
      expect(res.caloriesRange, '202-252 kcal');
      expect(res.workoutRating, closeTo(8.2, 0.01));
      expect(res.exercises.single.exerciseType, 'cardio');
      expect(res.exercises.single.sets.single.durationSeconds, 258);
      expect(res.exercises.single.sets.single.distanceMeters, 1000);
    });

    test('CoachChatMessage round-trips JSON cleanly', () {
      const msg = CoachChatMessage(
        role: 'model',
        text: 'Eat 40g protein for dinner.',
        createdAt: '2026-12-31T12:00:00',
      );
      final parsed = CoachChatMessage.fromJson(msg.toJson());
      expect(parsed.isUser, isFalse);
      expect(parsed.text, 'Eat 40g protein for dinner.');
      expect(parsed.createdAt, '2026-12-31T12:00:00');
    });

    test('ParsedInBodyResult parses metrics and validates date', () {
      final res = ParsedInBodyResult.fromJson({
        'weight_kg': 74.6,
        'height_cm': 175,
        'body_fat_pct': 18.4,
        'skeletal_muscle_kg': 34.2,
        'visceral_fat_level': 6,
        'bmr_kcal': 1680,
        'body_water_pct': 59.8,
        'measured_date': '2026-12-31',
        'notes': 'TBW converted from L to %',
      });
      expect(res.hasAnyMetric, isTrue);
      expect(res.weightKg, 74.6);
      expect(res.bodyFatPct, 18.4);
      expect(res.measuredDate, '2026-12-31');

      final badDate = ParsedInBodyResult.fromJson({'measured_date': 'Dec 31'});
      expect(badDate.measuredDate, isNull);
      expect(badDate.hasAnyMetric, isFalse);
    });

    test('ParsedWorkoutResult handles missing sets safely', () {
      final res = ParsedWorkoutResult.fromJson({
        'session_title': 'Push Day',
        'exercises': [
          {
            'raw_name': 'bench',
            'matched_exercise_id': 1,
            'canonical_name': 'Barbell Bench Press',
            'sets': [
              {'reps': 8, 'weight_kg': 60, 'is_warmup': false},
              {'reps': 8, 'weight_kg': 60, 'is_warmup': false},
            ],
          },
        ],
        'ambiguities': ['Check bar weight'],
      });
      expect(res.sessionTitle, 'Push Day');
      expect(res.exercises.single.sets.length, 2);
      expect(res.ambiguities.single, 'Check bar weight');
    });
  });
}
