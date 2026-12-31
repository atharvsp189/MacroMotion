import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../app/theme.dart';
import '../../core/db/app_database.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';
import 'exercise_form_guide.dart';

class EditableSet {
  EditableSet({
    this.reps = 10,
    this.weightKg = 0,
    this.isWarmup = false,
    this.durationSeconds,
    this.distanceMeters,
    this.caloriesKcal,
    this.intensityNote = '',
  });

  int reps;
  double weightKg;
  bool isWarmup;
  int? durationSeconds;
  double? distanceMeters;
  double? caloriesKcal;
  String intensityNote;
}

class EditableExercise {
  EditableExercise({
    required this.name,
    this.exerciseId,
    this.exerciseType = 'strength',
    this.notes = '',
    List<EditableSet>? sets,
  }) : sets = sets ?? [EditableSet()];

  String name;
  int? exerciseId;
  String exerciseType; // 'strength' | 'cardio' | 'bodyweight' | 'mobility'
  String notes;
  List<EditableSet> sets;
}

Future<bool?> showWorkoutEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  required DateTime targetDate,
  String initialTitle = 'Workout',
  List<EditableExercise>? initialExercises,
  List<String> ambiguities = const [],
  String rawTranscript = '',
  String initialNotes = '',
  double? estimatedCaloriesKcal,
  String caloriesRange = '',
  double? workoutRating,
  String workoutFeedback = '',
  int? existingSessionId,
  int? templateId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _WorkoutEditorSheet(
      targetDate: targetDate,
      initialTitle: initialTitle,
      initialExercises: initialExercises ?? const [],
      ambiguities: ambiguities,
      rawTranscript: rawTranscript,
      initialNotes: initialNotes,
      estimatedCaloriesKcal: estimatedCaloriesKcal,
      caloriesRange: caloriesRange,
      workoutRating: workoutRating,
      workoutFeedback: workoutFeedback,
      existingSessionId: existingSessionId,
      templateId: templateId,
    ),
  );
}

Future<Exercise?> showCreateExerciseDialog(
  BuildContext context,
  WidgetRef ref, {
  String initialName = '',
}) async {
  String nameText = initialName;
  String aliasesText = '';
  String gifUrlText = '';
  String? pickedGifPath;
  String muscleGroup = 'Cardio';
  String equipment = 'Machine';
  String exerciseType = 'cardio';

  const muscleGroups = [
    'Chest',
    'Back',
    'Shoulders',
    'Legs',
    'Arms',
    'Core',
    'Cardio',
    'Mobility',
    'Other',
  ];
  const equipments = [
    'Barbell',
    'Dumbbell',
    'Cable',
    'Machine',
    'Bodyweight',
    'Other',
  ];
  const types = [
    ('strength', 'Strength (weight & reps)'),
    ('cardio', 'Cardio (time / distance / kcal)'),
    ('bodyweight', 'Bodyweight (reps)'),
    ('mobility', 'Warm-up / Mobility / Stretch'),
  ];

  return showDialog<Exercise>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('New exercise'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: nameText,
                onChanged: (v) => nameText = v,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Exercise name',
                  hintText: 'Rowing machine',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: exerciseType,
                decoration: const InputDecoration(labelText: 'Type'),
                items: types
                    .map(
                      (t) => DropdownMenuItem(value: t.$1, child: Text(t.$2)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => exerciseType = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: muscleGroup,
                      decoration: const InputDecoration(labelText: 'Group'),
                      items: muscleGroups
                          .map(
                            (m) => DropdownMenuItem(value: m, child: Text(m)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => muscleGroup = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: equipment,
                      decoration: const InputDecoration(labelText: 'Equipment'),
                      items: equipments
                          .map(
                            (e) => DropdownMenuItem(value: e, child: Text(e)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => equipment = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: aliasesText,
                onChanged: (v) => aliasesText = v,
                decoration: const InputDecoration(
                  labelText: 'Aliases (comma separated)',
                  hintText: 'ski, skierg',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: gifUrlText,
                onChanged: (v) => gifUrlText = v,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Form GIF URL (optional)',
                  hintText: 'https://.../form.gif',
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                    );
                    if (picked != null) {
                      setDialogState(() => pickedGifPath = picked.path);
                    }
                  },
                  icon: const Icon(LucideIcons.imagePlus, size: 15),
                  label: Text(
                    pickedGifPath != null
                        ? 'GIF selected'
                        : 'Upload local GIF (optional)',
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameText.trim();
              if (name.isEmpty) return;
              final aliases = aliasesText
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              String? localFileName;
              if (pickedGifPath != null) {
                final dir =
                    await ref.read(backupServiceProvider).attachmentsDirectory();
                final ext = p.extension(pickedGifPath!).toLowerCase();
                localFileName =
                    'form_${const Uuid().v4()}${ext.isEmpty ? '.gif' : ext}';
                await File(pickedGifPath!).copy(p.join(dir.path, localFileName));
              }
              final ex = await ref.read(databaseProvider).findOrCreateExercise(
                    name: name,
                    muscleGroup: muscleGroup,
                    equipment: equipment,
                    exerciseType: exerciseType,
                    aliases: aliases,
                    formMediaFileName: localFileName,
                    formMediaUrl:
                        gifUrlText.trim().isEmpty ? null : gifUrlText.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx, ex);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

class _WorkoutEditorSheet extends ConsumerStatefulWidget {
  const _WorkoutEditorSheet({
    required this.targetDate,
    required this.initialTitle,
    required this.initialExercises,
    required this.ambiguities,
    required this.rawTranscript,
    required this.initialNotes,
    this.estimatedCaloriesKcal,
    this.caloriesRange = '',
    this.workoutRating,
    this.workoutFeedback = '',
    this.existingSessionId,
    this.templateId,
  });

  final DateTime targetDate;
  final String initialTitle;
  final List<EditableExercise> initialExercises;
  final List<String> ambiguities;
  final String rawTranscript;
  final String initialNotes;
  final double? estimatedCaloriesKcal;
  final String caloriesRange;
  final double? workoutRating;
  final String workoutFeedback;
  final int? existingSessionId;
  final int? templateId;

  @override
  ConsumerState<_WorkoutEditorSheet> createState() =>
      _WorkoutEditorSheetState();
}

class _WorkoutEditorSheetState extends ConsumerState<_WorkoutEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _estCalCtrl;
  late final TextEditingController _ratingCtrl;
  late final TextEditingController _feedbackCtrl;
  late final List<EditableExercise> _exercises;
  late DateTime _sessionDate;
  late String _caloriesRange;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _notesCtrl = TextEditingController(text: widget.initialNotes);
    _estCalCtrl = TextEditingController(
      text: widget.estimatedCaloriesKcal != null
          ? formatNumber(widget.estimatedCaloriesKcal!, decimals: 0)
          : '',
    );
    _ratingCtrl = TextEditingController(
      text: widget.workoutRating != null
          ? formatNumber(widget.workoutRating!)
          : '',
    );
    _feedbackCtrl = TextEditingController(text: widget.workoutFeedback);
    _caloriesRange = widget.caloriesRange;
    _exercises = widget.initialExercises
        .map(
          (e) => EditableExercise(
            name: e.name,
            exerciseId: e.exerciseId,
            exerciseType: e.exerciseType,
            notes: e.notes,
            sets: e.sets
                .map(
                  (s) => EditableSet(
                    reps: s.reps,
                    weightKg: s.weightKg,
                    isWarmup: s.isWarmup,
                    durationSeconds: s.durationSeconds,
                    distanceMeters: s.distanceMeters,
                    caloriesKcal: s.caloriesKcal,
                    intensityNote: s.intensityNote,
                  ),
                )
                .toList(),
          ),
        )
        .toList();
    _sessionDate = widget.targetDate;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    _estCalCtrl.dispose();
    _ratingCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickOrCreateExercise({int? replaceIndex}) async {
    final catalog = await ref.read(databaseProvider).getAllExercises();
    if (!mounted) return;
    final picked = await showDialog<
        ({int? id, String name, String type, bool createNew})>(
      context: context,
      builder: (ctx) => _ExercisePickerDialog(catalog: catalog),
    );
    if (picked == null || !mounted) return;

    int? id = picked.id;
    String name = picked.name;
    String type = picked.type;
    if (picked.createNew) {
      final created = await showCreateExerciseDialog(
        context,
        ref,
        initialName: picked.name,
      );
      if (created == null || !mounted) return;
      id = created.id;
      name = created.name;
      type = created.exerciseType;
    }

    setState(() {
      if (replaceIndex != null) {
        _exercises[replaceIndex].exerciseId = id;
        _exercises[replaceIndex].name = name;
        _exercises[replaceIndex].exerciseType = type;
      } else {
        _exercises.add(
          EditableExercise(
            name: name,
            exerciseId: id,
            exerciseType: type,
            sets: [
              type == 'cardio'
                  ? EditableSet(reps: 0, weightKg: 0, durationSeconds: 600)
                  : type == 'mobility'
                      ? EditableSet(
                          reps: 0,
                          weightKg: 0,
                          intensityNote: 'Completed',
                        )
                      : EditableSet(reps: 10, weightKg: 0),
            ],
          ),
        );
      }
    });
  }

  Future<void> _save() async {
    if (_exercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one exercise')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final entryInputs = <WorkoutEntryInput>[];
      for (final ex in _exercises) {
        int exId;
        if (ex.exerciseId != null) {
          exId = ex.exerciseId!;
        } else {
          final created = await db.findOrCreateExercise(
            name: ex.name,
            exerciseType: ex.exerciseType,
            muscleGroup: ex.exerciseType == 'cardio'
                ? 'Cardio'
                : ex.exerciseType == 'mobility'
                    ? 'Mobility'
                    : 'Other',
          );
          exId = created.id;
        }
        entryInputs.add(
          WorkoutEntryInput(
            exerciseId: exId,
            notes: ex.notes,
            sets: ex.sets
                .map(
                  (s) => WorkoutSetInput(
                    reps: s.reps,
                    weightKg: s.weightKg,
                    isWarmup: s.isWarmup,
                    durationSeconds: s.durationSeconds,
                    distanceMeters: s.distanceMeters,
                    caloriesKcal: s.caloriesKcal,
                    intensityNote: s.intensityNote,
                  ),
                )
                .toList(),
          ),
        );
      }

      final now = DateTime.now();
      final startedAt = DateTime(
        _sessionDate.year,
        _sessionDate.month,
        _sessionDate.day,
        now.hour,
        now.minute,
        now.second,
      );

      final estCal = double.tryParse(_estCalCtrl.text.trim());
      final rating = double.tryParse(_ratingCtrl.text.trim())?.clamp(1.0, 10.0);

      final sessionId = await db.saveCompleteWorkout(
        existingSessionId: widget.existingSessionId,
        title: _titleCtrl.text.trim().isEmpty
            ? 'Workout'
            : _titleCtrl.text.trim(),
        startedAt: startedAt,
        entries: entryInputs,
        templateId: widget.templateId,
        rawTranscript: widget.rawTranscript,
        notes: _notesCtrl.text.trim(),
        estimatedCaloriesKcal: estCal,
        caloriesRange: _caloriesRange,
        workoutRating: rating,
        workoutFeedback: _feedbackCtrl.text.trim(),
      );

      final savedDetail = await db.getWorkoutSessionDetail(sessionId);
      await ref.read(memoryServiceProvider).syncSafely();
      if (!mounted) return;
      Navigator.pop(context, true);
      final prs = savedDetail.totalPrs;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            prs > 0
                ? 'Workout saved · $prs new PR${prs == 1 ? '' : 's'}'
                : 'Workout saved',
          ),
          backgroundColor: prs > 0 ? AppColors.success : AppColors.ink,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSummary = _estCalCtrl.text.trim().isNotEmpty ||
        _ratingCtrl.text.trim().isNotEmpty ||
        _feedbackCtrl.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingSessionId != null ? 'Edit workout' : 'Review workout',
        ),
        leading: IconButton(
          icon: const Icon(LucideIcons.x, size: 20),
          onPressed: () => Navigator.pop(context, false),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (widget.ambiguities.isNotEmpty) ...[
            MinimalCard(
              color: AppColors.warningTint,
              borderColor: AppColors.warning.withValues(alpha: 0.25),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        LucideIcons.info,
                        size: 16,
                        color: AppColors.warning,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Double-check these items',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...widget.ambiguities.map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '· $a',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (hasSummary) ...[
            MinimalCard(
              color: AppColors.surfaceRaised,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (_ratingCtrl.text.trim().isNotEmpty)
                        PillBadge(
                          label: 'Rating ${_ratingCtrl.text.trim()}/10',
                          color: AppColors.success,
                          background: AppColors.successTint,
                          dotColor: AppColors.success,
                          mono: true,
                        ),
                      if (_estCalCtrl.text.trim().isNotEmpty)
                        PillBadge(
                          label: _caloriesRange.isNotEmpty
                              ? _caloriesRange
                              : '~${_estCalCtrl.text.trim()} kcal',
                          color: AppColors.ink,
                          background: AppColors.surface,
                          mono: true,
                        ),
                    ],
                  ),
                  if (_feedbackCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _feedbackCtrl.text.trim(),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.inkSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'Session title'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _sessionDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 30)),
                  );
                  if (picked != null && mounted) {
                    setState(() => _sessionDate = picked);
                  }
                },
                icon: const Icon(LucideIcons.calendar, size: 15),
                label: Text(
                  toDateKey(_sessionDate).substring(5),
                  style: monoStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _estCalCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Est. burn (kcal)',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _ratingCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Rating (1–10)',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: 24),
          const SectionLabel('Exercises'),
          const SizedBox(height: 8),
          ..._exercises.asMap().entries.map((entry) {
            final exIndex = entry.key;
            final ex = entry.value;
            final isCardioOrMobility = ex.exerciseType == 'cardio' ||
                ex.exerciseType == 'mobility' ||
                ex.sets.any(
                  (s) =>
                      s.durationSeconds != null ||
                      s.distanceMeters != null ||
                      s.caloriesKcal != null,
                );

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MinimalCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () =>
                                _pickOrCreateExercise(replaceIndex: exIndex),
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    ex.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  LucideIcons.arrowLeftRight,
                                  size: 14,
                                  color: AppColors.inkMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        PillBadge(
                          label: ex.exerciseId == null
                              ? 'New · ${ex.exerciseType}'
                              : ex.exerciseType,
                          color: ex.exerciseId == null
                              ? AppColors.protein
                              : AppColors.inkMuted,
                          background: AppColors.surfaceRaised,
                        ),
                        if (ex.exerciseId != null) ...[
                          const SizedBox(width: 2),
                          IconButton(
                            tooltip: 'Form GIF',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            icon: const Icon(
                              LucideIcons.playCircle,
                              size: 16,
                              color: AppColors.inkMuted,
                            ),
                            onPressed: () => showExerciseFormPreviewSheet(
                              context,
                              ref,
                              exerciseId: ex.exerciseId!,
                            ),
                          ),
                        ],
                        const SizedBox(width: 2),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          icon: const Icon(
                            LucideIcons.trash2,
                            size: 16,
                            color: AppColors.inkMuted,
                          ),
                          onPressed: () =>
                              setState(() => _exercises.removeAt(exIndex)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (isCardioOrMobility)
                      ...ex.sets.asMap().entries.map((setEntry) {
                        final sIndex = setEntry.key;
                        final s = setEntry.value;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      key: ValueKey('dur_${exIndex}_$sIndex'),
                                      initialValue:
                                          formatDuration(s.durationSeconds),
                                      decoration: const InputDecoration(
                                        labelText: 'Duration',
                                        hintText: '4:18',
                                        isDense: true,
                                      ),
                                      onChanged: (v) =>
                                          s.durationSeconds =
                                              parseDurationSeconds(v),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      key: ValueKey('dist_${exIndex}_$sIndex'),
                                      initialValue: s.distanceMeters != null
                                          ? formatNumber(s.distanceMeters!)
                                          : '',
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'Distance (m)',
                                        isDense: true,
                                      ),
                                      onChanged: (v) => s.distanceMeters =
                                          double.tryParse(v.trim()),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      key: ValueKey('kcal_${exIndex}_$sIndex'),
                                      initialValue: s.caloriesKcal != null
                                          ? formatNumber(
                                              s.caloriesKcal!,
                                              decimals: 0,
                                            )
                                          : '',
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'kcal',
                                        isDense: true,
                                      ),
                                      onChanged: (v) => s.caloriesKcal =
                                          double.tryParse(v.trim()),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      key: ValueKey('int_${exIndex}_$sIndex'),
                                      initialValue: s.intensityNote,
                                      decoration: const InputDecoration(
                                        labelText: 'Intensity',
                                        hintText: 'Moderate',
                                        isDense: true,
                                      ),
                                      onChanged: (v) =>
                                          s.intensityNote = v.trim(),
                                    ),
                                  ),
                                  if (ex.sets.length > 1)
                                    IconButton(
                                      icon: const Icon(LucideIcons.x, size: 16),
                                      onPressed: () => setState(
                                        () => ex.sets.removeAt(sIndex),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      })
                    else ...[
                      const Row(
                        children: [
                          SizedBox(
                            width: 32,
                            child: Text(
                              'Set',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Weight (kg)',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Reps',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text(
                              'Warm',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          SizedBox(width: 32),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...ex.sets.asMap().entries.map((setEntry) {
                        final sIndex = setEntry.key;
                        final s = setEntry.value;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 32,
                                child: Text(
                                  s.isWarmup ? 'W' : '${sIndex + 1}',
                                  style: monoStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: s.isWarmup
                                        ? AppColors.warning
                                        : AppColors.inkSecondary,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: TextFormField(
                                  key: ValueKey(
                                    'w_${exIndex}_${sIndex}_${ex.sets.length}',
                                  ),
                                  initialValue: formatNumber(s.weightKg),
                                  style: monoStyle(fontSize: 13),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  ),
                                  onChanged: (v) {
                                    s.weightKg = double.tryParse(v.trim()) ?? 0;
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  key: ValueKey(
                                    'r_${exIndex}_${sIndex}_${ex.sets.length}',
                                  ),
                                  initialValue: s.reps.toString(),
                                  style: monoStyle(fontSize: 13),
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  ),
                                  onChanged: (v) {
                                    s.reps = int.tryParse(v.trim()) ?? 0;
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 44,
                                child: Tooltip(
                                  message: 'Warmup set',
                                  child: Checkbox(
                                    value: s.isWarmup,
                                    visualDensity: VisualDensity.compact,
                                    onChanged: (v) => setState(
                                      () => s.isWarmup = v ?? false,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                icon: const Icon(
                                  LucideIcons.x,
                                  size: 16,
                                  color: AppColors.inkMuted,
                                ),
                                onPressed: ex.sets.length <= 1
                                    ? null
                                    : () => setState(
                                          () => ex.sets.removeAt(sIndex),
                                        ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    TextButton.icon(
                      onPressed: () {
                        final prev = ex.sets.isNotEmpty
                            ? ex.sets.last
                            : EditableSet(reps: 10, weightKg: 0);
                        setState(() {
                          ex.sets.add(
                            EditableSet(
                              reps: prev.reps,
                              weightKg: prev.weightKg,
                              durationSeconds: prev.durationSeconds,
                              distanceMeters: prev.distanceMeters,
                              caloriesKcal: prev.caloriesKcal,
                              intensityNote: prev.intensityNote,
                            ),
                          );
                        });
                      },
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(LucideIcons.plus, size: 14),
                      label: Text(isCardioOrMobility ? 'Add entry' : 'Add set'),
                    ),
                  ],
                ),
              ),
            );
          }),
          OutlinedButton.icon(
            onPressed: () => _pickOrCreateExercise(),
            icon: const Icon(LucideIcons.plus, size: 16),
            label: const Text('Add exercise'),
          ),
        ],
      ),
    );
  }
}

class _ExercisePickerDialog extends StatefulWidget {
  const _ExercisePickerDialog({required this.catalog});

  final List<Exercise> catalog;

  @override
  State<_ExercisePickerDialog> createState() => _ExercisePickerDialogState();
}

class _ExercisePickerDialogState extends State<_ExercisePickerDialog> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final norm = normalizeText(_query);
    final filtered = widget.catalog.where((e) {
      if (norm.isEmpty) return true;
      return e.normalizedName.contains(norm) ||
          e.muscleGroup.toLowerCase().contains(norm) ||
          e.exerciseType.toLowerCase().contains(norm) ||
          decodeAliases(e.aliasesJson)
              .any((a) => normalizeText(a).contains(norm));
    }).toList();

    return AlertDialog(
      title: const Text('Choose exercise'),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(
          children: [
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search exercises',
                prefixIcon: Icon(
                  LucideIcons.search,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length + 1,
                itemBuilder: (ctx, i) {
                  if (i == filtered.length) {
                    final custom = _query.trim();
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: const Icon(LucideIcons.circlePlus, size: 18),
                      title: Text(
                        custom.isEmpty
                            ? 'Create new exercise'
                            : 'Create "$custom"',
                      ),
                      onTap: () => Navigator.pop(
                        ctx,
                        (
                          id: null,
                          name: custom,
                          type: 'cardio',
                          createNew: true,
                        ),
                      ),
                    );
                  }
                  final ex = filtered[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    dense: true,
                    title: Text(ex.name),
                    subtitle: Text(
                      '${ex.muscleGroup} · ${ex.equipment} · ${ex.exerciseType}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onTap: () => Navigator.pop(
                      ctx,
                      (
                        id: ex.id,
                        name: ex.name,
                        type: ex.exerciseType,
                        createNew: false,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
