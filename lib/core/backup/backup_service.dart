import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../db/app_database.dart';
import '../units/metrics.dart';

class BackupService {
  BackupService(this.db);

  final AppDatabase db;

  Future<Directory> attachmentsDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'attachments'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> resolveAttachmentFile(String fileName) async {
    final dir = await attachmentsDirectory();
    return File(p.join(dir.path, fileName));
  }

  Future<File> createZipBackup() async {
    final payload = await db.exportAllTablesAsJson();
    final jsonBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(payload));

    final archive = Archive();
    archive.addFile(ArchiveFile('data.json', jsonBytes.length, jsonBytes));

    final docs = await getApplicationDocumentsDirectory();
    for (final extra in const ['memory.md', 'coach_chat.json']) {
      final file = File(p.join(docs.path, extra));
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        archive.addFile(ArchiveFile(extra, bytes.length, bytes));
      }
    }

    final attachDir = await attachmentsDirectory();
    if (await attachDir.exists()) {
      await for (final entity in attachDir.list()) {
        if (entity is File) {
          final bytes = await entity.readAsBytes();
          final name = p.basename(entity.path);
          archive.addFile(
            ArchiveFile('attachments/$name', bytes.length, bytes),
          );
        }
      }
    }

    final zipBytes = ZipEncoder().encode(archive);
    final tempDir = await getTemporaryDirectory();
    final stamp = toDateKey(DateTime.now());
    final outFile = File(p.join(tempDir.path, 'macromotion_backup_$stamp.zip'));
    await outFile.writeAsBytes(zipBytes, flush: true);
    return outFile;
  }

  Future<void> shareZipBackup() async {
    final file = await createZipBackup();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'MacroMotion Backup',
      ),
    );
  }

  Future<bool> pickAndRestoreZipBackup() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    final path = files.isEmpty ? null : files.single.path;
    if (path == null) return false;
    await restoreFromZipFile(File(path));
    return true;
  }

  Future<void> restoreFromZipFile(File zipFile) async {
    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final dataEntry = archive.findFile('data.json');
    if (dataEntry == null) {
      throw const FormatException('Invalid backup: missing data.json.');
    }
    final jsonText = utf8.decode(dataEntry.content as List<int>);
    final payload = jsonDecode(jsonText);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON format.');
    }

    final schemaVersion = payload['schema_version'];
    if (schemaVersion is int && schemaVersion > db.schemaVersion) {
      throw FormatException(
        'Backup schema v$schemaVersion is newer than supported v${db.schemaVersion}.',
      );
    }

    await db.restoreAllTablesFromJson(payload);

    final docs = await getApplicationDocumentsDirectory();
    for (final extra in const ['memory.md', 'coach_chat.json']) {
      final entry = archive.findFile(extra);
      if (entry != null) {
        final outFile = File(p.join(docs.path, extra));
        await outFile.writeAsBytes(entry.content as List<int>, flush: true);
      }
    }

    final attachDir = await attachmentsDirectory();
    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.name.startsWith('attachments/')) {
        final name = p.basename(file.name);
        if (name.isEmpty) continue;
        final out = File(p.join(attachDir.path, name));
        await out.writeAsBytes(file.content as List<int>, flush: true);
      }
    }
  }

  Future<void> shareNutritionCsv() async {
    final logs = await (db.select(db.foodLogs)).get();
    final rows = <List<Object?>>[
      [
        'date',
        'logged_at',
        'meal_type',
        'status',
        'item_name',
        'portion',
        'calories_kcal',
        'protein_g',
        'carbs_g',
        'fat_g',
        'raw_input',
        'ai_notes',
      ],
      ...logs.map((e) => [
            e.dateKey,
            e.loggedAt,
            e.mealType,
            e.status,
            e.itemName,
            e.portion,
            e.caloriesKcal,
            e.proteinG,
            e.carbsG,
            e.fatG,
            e.rawInput,
            e.aiNotes,
          ]),
    ];
    await _shareCsv('nutrition_export', rows);
  }

  Future<void> shareWorkoutsCsv() async {
    final details = await db.getAllWorkoutsWithDetails();
    final rows = <List<Object?>>[
      [
        'date',
        'session_title',
        'status',
        'exercise',
        'set_number',
        'reps',
        'weight_kg',
        'duration_seconds',
        'distance_meters',
        'calories_kcal',
        'intensity_note',
        'is_warmup',
        'is_pr',
        'estimated_1rm',
        'workout_rating',
        'notes',
      ],
    ];
    for (final d in details) {
      if (d.entries.isEmpty) {
        rows.add([
          d.session.dateKey,
          d.session.title,
          d.session.status,
          '',
          '',
          '',
          '',
          '',
          '',
          d.session.estimatedCaloriesKcal ?? '',
          '',
          '',
          '',
          '',
          d.session.workoutRating ?? '',
          d.session.rawTranscript.isNotEmpty
              ? d.session.rawTranscript
              : d.session.notes,
        ]);
        continue;
      }
      for (final entry in d.entries) {
        for (final s in entry.sets) {
          rows.add([
            d.session.dateKey,
            d.session.title,
            d.session.status,
            entry.exercise.name,
            s.setNumber,
            s.reps,
            s.weightKg,
            s.durationSeconds ?? '',
            s.distanceMeters ?? '',
            s.caloriesKcal ?? '',
            s.intensityNote,
            s.isWarmup,
            s.isPr,
            s.estimated1Rm.toStringAsFixed(1),
            d.session.workoutRating ?? '',
            entry.entry.notes,
          ]);
        }
      }
    }
    await _shareCsv('workouts_export', rows);
  }

  Future<void> shareBodyCompCsv() async {
    final logs = await (db.select(db.bodyCompLogs)).get();
    final rows = <List<Object?>>[
      [
        'date',
        'measured_at',
        'height_cm',
        'weight_kg',
        'bmi',
        'body_fat_pct',
        'skeletal_muscle_kg',
        'visceral_fat_level',
        'bmr_kcal',
        'body_water_pct',
        'source',
        'notes',
      ],
      ...logs.map((e) => [
            e.dateKey,
            e.measuredAt,
            e.heightCm,
            e.weightKg,
            e.bmi.toStringAsFixed(1),
            e.bodyFatPct ?? '',
            e.skeletalMuscleKg ?? '',
            e.visceralFatLevel ?? '',
            e.bmrKcal ?? '',
            e.bodyWaterPct ?? '',
            e.source,
            e.notes,
          ]),
    ];
    await _shareCsv('body_comp_export', rows);
  }

  Future<void> _shareCsv(String prefix, List<List<Object?>> rows) async {
    final tempDir = await getTemporaryDirectory();
    final stamp = toDateKey(DateTime.now());
    final file = File(p.join(tempDir.path, '${prefix}_$stamp.csv'));
    await file.writeAsString(encodeCsv(rows), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'MacroMotion CSV Export ($prefix)',
      ),
    );
  }
}
