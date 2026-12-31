import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../db/app_database.dart';
import '../units/metrics.dart';

class CoachChatMessage {
  const CoachChatMessage({
    required this.role, // 'user' | 'model'
    required this.text,
    required this.createdAt,
  });

  factory CoachChatMessage.fromJson(Map<String, dynamic> json) {
    final role = (json['role'] ?? 'user').toString() == 'model'
        ? 'model'
        : 'user';
    return CoachChatMessage(
      role: role,
      text: (json['text'] ?? '').toString(),
      createdAt: (json['created_at'] ?? toIsoLocal(DateTime.now())).toString(),
    );
  }

  final String role;
  final String text;
  final String createdAt;

  bool get isUser => role == 'user';

  Map<String, dynamic> toJson() => {
        'role': role,
        'text': text,
        'created_at': createdAt,
      };
}

class MemoryService {
  MemoryService(this.db);

  final AppDatabase db;

  static const String fileName = 'memory.md';
  static const String chatFileName = 'coach_chat.json';
  static const String _notesHeading = '## Preferences, Injuries & Notes';
  static const String _suggestionsHeading = '## AI Coach Suggestions';

  Future<File> memoryFile() async {
    final docs = await getApplicationDocumentsDirectory();
    return File(p.join(docs.path, fileName));
  }

  Future<File> chatFile() async {
    final docs = await getApplicationDocumentsDirectory();
    return File(p.join(docs.path, chatFileName));
  }

  Future<List<CoachChatMessage>> loadChatHistory() async {
    final file = await chatFile();
    if (!await file.exists()) return const [];
    try {
      final raw = jsonDecode(await file.readAsString());
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((e) => CoachChatMessage.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<void> saveChatHistory(List<CoachChatMessage> messages) async {
    final file = await chatFile();
    final encoded = jsonEncode(messages.map((m) => m.toJson()).toList());
    await file.writeAsString(encoded, flush: true);
  }

  Future<void> clearChatHistory() async {
    final file = await chatFile();
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<String> load() async {
    final file = await memoryFile();
    if (!await file.exists()) {
      final initial = await _buildMarkdown(
        existingNotes:
            '- Add dietary preferences, primary objective (cut/bulk/recomp/endurance), schedule, or injuries here.',
        existingSuggestions:
            '- Ask the AI Coach a question in Chat and save useful advice here.',
      );
      await file.writeAsString(initial, flush: true);
      return initial;
    }
    return file.readAsString();
  }

  Future<void> save(String content) async {
    final file = await memoryFile();
    await file.writeAsString(content, flush: true);
  }

  Future<String> syncFromDatabase() async {
    final existing = await load();
    final notes = _extractSection(existing, _notesHeading) ??
        '- Add dietary preferences, primary objective (cut/bulk/recomp/endurance), schedule, or injuries here.';
    final suggestions = _extractSection(existing, _suggestionsHeading) ??
        '- Ask the AI Coach a question in Chat and save useful advice here.';
    final updated = await _buildMarkdown(
      existingNotes: notes,
      existingSuggestions: suggestions,
    );
    await save(updated);
    return updated;
  }

  /// Best-effort sync after local mutations so memory.md stays fresh on disk.
  Future<void> syncSafely() async {
    try {
      await syncFromDatabase();
    } catch (_) {}
  }

  Future<String> updateSuggestions(String suggestionsMarkdown) async {
    final current = await syncFromDatabase();
    final stamp = toIsoLocal(DateTime.now()).replaceFirst('T', ' ');
    final clean = suggestionsMarkdown.trim();
    final formatted = '_Updated: ${stamp}_\n\n$clean';
    final updated = _replaceSection(current, _suggestionsHeading, formatted);
    await save(updated);
    return updated;
  }

  Future<String> appendSavedNote(String text) async {
    final current = await syncFromDatabase();
    final existing = _extractSection(current, _suggestionsHeading) ?? '';
    final stamp = toDateKey(DateTime.now());
    final clean = text.trim();
    final entry = '### Saved $stamp\n$clean';
    final merged = existing.isEmpty ||
            existing.startsWith('- Ask the AI Coach') ||
            existing.startsWith('- Tap **Generate')
        ? entry
        : '$entry\n\n$existing';
    final updated = _replaceSection(current, _suggestionsHeading, merged);
    await save(updated);
    return updated;
  }

  Future<void> shareMemoryFile() async {
    final file = await memoryFile();
    if (!await file.exists()) {
      await load();
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'MacroMotion User Memory (memory.md)',
      ),
    );
  }

  Future<String> _buildMarkdown({
    required String existingNotes,
    required String existingSuggestions,
  }) async {
    final profile = await db.getOrCreateProfile();
    final todayKey = toDateKey(DateTime.now());
    final goal = await db.getGoalForDate(todayKey);
    final bodyLogs = await db.watchBodyCompLogs().first;
    final allFood = await db.watchAllFoodLogs().first;
    final allWater = await db.watchAllWaterLogs().first;
    final workouts = await db.getAllWorkoutsWithDetails();

    // Today's exact progress.
    final todayFood = allFood
        .where((f) => f.status == 'confirmed' && f.dateKey == todayKey)
        .toList();
    final todayCal = todayFood.fold<double>(0, (s, e) => s + e.caloriesKcal);
    final todayP = todayFood.fold<double>(0, (s, e) => s + e.proteinG);
    final todayC = todayFood.fold<double>(0, (s, e) => s + e.carbsG);
    final todayF = todayFood.fold<double>(0, (s, e) => s + e.fatG);
    final todayWater = allWater
        .where((w) => w.dateKey == todayKey)
        .fold<int>(0, (s, w) => s + w.amountMl);

    // 7-day nutrition averages.
    final cutoffKey = toDateKey(
      DateTime.now().subtract(const Duration(days: 6)),
    );
    final recentFood = allFood.where(
      (f) => f.status == 'confirmed' && f.dateKey.compareTo(cutoffKey) >= 0,
    );
    final calByDay = <String, double>{};
    final pByDay = <String, double>{};
    final cByDay = <String, double>{};
    final fByDay = <String, double>{};
    for (final f in recentFood) {
      calByDay[f.dateKey] = (calByDay[f.dateKey] ?? 0) + f.caloriesKcal;
      pByDay[f.dateKey] = (pByDay[f.dateKey] ?? 0) + f.proteinG;
      cByDay[f.dateKey] = (cByDay[f.dateKey] ?? 0) + f.carbsG;
      fByDay[f.dateKey] = (fByDay[f.dateKey] ?? 0) + f.fatG;
    }
    final waterByDay = <String, int>{};
    for (final w in allWater) {
      if (w.dateKey.compareTo(cutoffKey) >= 0) {
        waterByDay[w.dateKey] = (waterByDay[w.dateKey] ?? 0) + w.amountMl;
      }
    }

    final foodDays = calByDay.length;
    final avgCal = foodDays == 0
        ? 0.0
        : calByDay.values.reduce((a, b) => a + b) / foodDays;
    final avgP = foodDays == 0
        ? 0.0
        : pByDay.values.reduce((a, b) => a + b) / foodDays;
    final avgC = foodDays == 0
        ? 0.0
        : cByDay.values.reduce((a, b) => a + b) / foodDays;
    final avgF = foodDays == 0
        ? 0.0
        : fByDay.values.reduce((a, b) => a + b) / foodDays;
    final avgWater = waterByDay.isEmpty
        ? 0
        : (waterByDay.values.reduce((a, b) => a + b) / waterByDay.length)
            .round();

    final buf = StringBuffer()
      ..writeln('# User Memory & AI Coach (`memory.md`)')
      ..writeln()
      ..writeln(
        '_Last synced: ${toIsoLocal(DateTime.now()).replaceFirst('T', ' ')}_',
      )
      ..writeln()
      ..writeln('## Profile')
      ..writeln('- **Name:** ${profile.name}')
      ..writeln('- **Height:** ${formatNumber(profile.heightCm)} cm')
      ..writeln('- **Units:** Metric (kg, cm, ml)')
      ..writeln()
      ..writeln('## Current Goals')
      ..writeln(
        '- **Calories:** ${formatNumber(goal.caloriesKcal, decimals: 0)} kcal / day',
      )
      ..writeln(
        '- **Protein:** ${formatNumber(goal.proteinG, decimals: 0)} g / day',
      )
      ..writeln(
        '- **Carbs:** ${formatNumber(goal.carbsG, decimals: 0)} g / day',
      )
      ..writeln('- **Fat:** ${formatNumber(goal.fatG, decimals: 0)} g / day')
      ..writeln('- **Water:** ${goal.waterMl} ml / day')
      ..writeln()
      ..writeln('## Today ($todayKey)')
      ..writeln(
        '- **Calories:** ${formatNumber(todayCal, decimals: 0)} / ${formatNumber(goal.caloriesKcal, decimals: 0)} kcal (${formatNumber(goal.caloriesKcal - todayCal, decimals: 0)} left)',
      )
      ..writeln(
        '- **Protein:** ${formatNumber(todayP, decimals: 0)} / ${formatNumber(goal.proteinG, decimals: 0)} g (${formatNumber(goal.proteinG - todayP, decimals: 0)} g left)',
      )
      ..writeln(
        '- **Carbs:** ${formatNumber(todayC, decimals: 0)} / ${formatNumber(goal.carbsG, decimals: 0)} g',
      )
      ..writeln(
        '- **Fat:** ${formatNumber(todayF, decimals: 0)} / ${formatNumber(goal.fatG, decimals: 0)} g',
      )
      ..writeln('- **Water:** $todayWater / ${goal.waterMl} ml');

    if (todayFood.isNotEmpty) {
      final mealNames = todayFood
          .map(
            (e) =>
                '${e.itemName} (${formatNumber(e.caloriesKcal, decimals: 0)} kcal)',
          )
          .join(', ');
      buf.writeln('- **Logged Meals:** $mealNames');
    }

    buf
      ..writeln()
      ..writeln('## Body Composition History');
    if (bodyLogs.isEmpty) {
      buf.writeln('- No body composition entry logged yet.');
    } else {
      for (final b in bodyLogs.take(3)) {
        final parts = <String>[
          '${formatNumber(b.weightKg)} kg',
          'BMI ${b.bmi.toStringAsFixed(1)} (${bmiCategory(b.bmi)})',
        ];
        if (b.bodyFatPct != null) {
          parts.add('BF ${formatNumber(b.bodyFatPct!)}%');
        }
        if (b.skeletalMuscleKg != null) {
          parts.add('Muscle ${formatNumber(b.skeletalMuscleKg!)} kg');
        }
        if (b.visceralFatLevel != null) {
          parts.add('Visceral ${formatNumber(b.visceralFatLevel!)}');
        }
        if (b.bmrKcal != null) {
          parts.add('BMR ${formatNumber(b.bmrKcal!, decimals: 0)} kcal');
        }
        if (b.bodyWaterPct != null) {
          parts.add('Water ${formatNumber(b.bodyWaterPct!)}%');
        }
        buf.writeln('- **${b.dateKey} (${b.source}):** ${parts.join(', ')}');
      }
    }

    buf
      ..writeln()
      ..writeln('## Recent 7-Day Nutrition Snapshot');
    if (foodDays == 0) {
      buf.writeln('- No meals logged in the past 7 days.');
    } else {
      buf
        ..writeln('- **Logged Days:** $foodDays / 7')
        ..writeln(
          '- **Avg Calories:** ${formatNumber(avgCal, decimals: 0)} kcal (goal ${formatNumber(goal.caloriesKcal, decimals: 0)})',
        )
        ..writeln(
          '- **Avg Protein:** ${formatNumber(avgP, decimals: 0)} g (goal ${formatNumber(goal.proteinG, decimals: 0)})',
        )
        ..writeln(
          '- **Avg Carbs:** ${formatNumber(avgC, decimals: 0)} g (goal ${formatNumber(goal.carbsG, decimals: 0)})',
        )
        ..writeln(
          '- **Avg Fat:** ${formatNumber(avgF, decimals: 0)} g (goal ${formatNumber(goal.fatG, decimals: 0)})',
        );
    }
    if (waterByDay.isNotEmpty) {
      buf.writeln('- **Avg Water:** $avgWater ml (goal ${goal.waterMl} ml)');
    }

    buf
      ..writeln()
      ..writeln('## Recent Workouts & PRs');
    final recentWorkouts = workouts
        .where((w) => w.session.status == 'confirmed')
        .take(5)
        .toList();
    if (recentWorkouts.isEmpty) {
      buf.writeln('- No workouts logged yet.');
    } else {
      for (final w in recentWorkouts) {
        final extras = <String>[];
        if (w.totalDurationSeconds > 0) {
          extras.add(formatDuration(w.totalDurationSeconds));
        }
        if (w.totalDistanceMeters > 0) {
          extras.add(formatDistance(w.totalDistanceMeters));
        }
        if (w.totalVolume > 0) {
          extras.add(formatVolume(w.totalVolume));
        }
        if (w.session.caloriesRange.isNotEmpty) {
          extras.add(w.session.caloriesRange);
        } else if (w.totalCalories > 0) {
          extras.add('~${formatNumber(w.totalCalories, decimals: 0)} kcal');
        }
        if (w.session.workoutRating != null) {
          extras.add('Rating ${formatNumber(w.session.workoutRating!)}/10');
        }
        if (w.totalPrs > 0) {
          extras.add('${w.totalPrs} PR');
        }
        final tail = extras.isEmpty ? '' : ' — ${extras.join(', ')}';
        buf.writeln('- **${w.session.dateKey} · ${w.session.title}**$tail');
        if (w.session.workoutFeedback.trim().isNotEmpty) {
          buf.writeln('  - Feedback: ${w.session.workoutFeedback.trim()}');
        }
        if (w.session.notes.trim().isNotEmpty) {
          buf.writeln('  - Notes: ${w.session.notes.trim()}');
        }
        for (final e in w.entries) {
          final summaryParts = <String>[];
          for (final s in e.sets) {
            if (s.durationSeconds != null ||
                s.distanceMeters != null ||
                s.caloriesKcal != null) {
              final cParts = <String>[];
              if (s.durationSeconds != null) {
                cParts.add(formatDuration(s.durationSeconds));
              }
              if (s.distanceMeters != null) {
                cParts.add(formatDistance(s.distanceMeters));
              }
              if (s.caloriesKcal != null) {
                cParts.add('${formatNumber(s.caloriesKcal!, decimals: 0)} kcal');
              }
              if (s.intensityNote.isNotEmpty) cParts.add(s.intensityNote);
              summaryParts.add(cParts.join(' / '));
            } else if (s.weightKg > 0 && s.reps > 0) {
              summaryParts.add(
                '${formatNumber(s.weightKg)}kg×${s.reps}${s.isWarmup ? 'W' : ''}',
              );
            } else if (s.reps > 0) {
              summaryParts.add('${s.reps} reps');
            } else if (s.intensityNote.isNotEmpty) {
              summaryParts.add(s.intensityNote);
            }
          }
          if (summaryParts.isNotEmpty) {
            buf.writeln('  - ${e.exercise.name}: ${summaryParts.join(', ')}');
          }
        }
      }
    }

    buf
      ..writeln()
      ..writeln(_notesHeading)
      ..writeln(existingNotes.trim())
      ..writeln()
      ..writeln(_suggestionsHeading)
      ..writeln(existingSuggestions.trim())
      ..writeln();

    return buf.toString();
  }

  static String? _extractSection(String markdown, String heading) {
    final idx = markdown.indexOf(heading);
    if (idx == -1) return null;
    final afterHeading = idx + heading.length;
    final nextHeading = markdown.indexOf('\n## ', afterHeading);
    final body = nextHeading == -1
        ? markdown.substring(afterHeading)
        : markdown.substring(afterHeading, nextHeading);
    final trimmed = body.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _replaceSection(
    String markdown,
    String heading,
    String newBody,
  ) {
    final idx = markdown.indexOf(heading);
    if (idx == -1) {
      return '$markdown\n\n$heading\n$newBody\n';
    }
    final afterHeading = idx + heading.length;
    final nextHeading = markdown.indexOf('\n## ', afterHeading);
    final prefix = markdown.substring(0, afterHeading);
    final suffix = nextHeading == -1 ? '' : markdown.substring(nextHeading);
    return '$prefix\n$newBody\n$suffix';
  }
}
