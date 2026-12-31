import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../app/theme.dart';
import '../../config/llm_config.dart';
import '../../core/db/app_database.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';
import 'workout_editor_sheet.dart';

Future<void> showVoiceWorkoutSheet(
  BuildContext context,
  WidgetRef ref, {
  required DateTime targetDate,
  WorkoutSession? existingDraft,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _VoiceWorkoutSheet(
      targetDate: targetDate,
      existingDraft: existingDraft,
    ),
  );
}

class _VoiceWorkoutSheet extends ConsumerStatefulWidget {
  const _VoiceWorkoutSheet({
    required this.targetDate,
    this.existingDraft,
  });

  final DateTime targetDate;
  final WorkoutSession? existingDraft;

  @override
  ConsumerState<_VoiceWorkoutSheet> createState() => _VoiceWorkoutSheetState();
}

class _VoiceWorkoutSheetState extends ConsumerState<_VoiceWorkoutSheet> {
  final AudioRecorder _recorder = AudioRecorder();
  final SpeechToText _deviceSpeech = SpeechToText();
  final _transcriptCtrl = TextEditingController();

  bool _useGeminiStt = LlmConfig.useGeminiForStt;
  bool _loadedMode = false;
  bool _deviceSpeechAvailable = false;

  bool _isRecording = false;
  bool _transcribing = false;
  bool _parsing = false;
  int _elapsedSeconds = 0;
  Timer? _timer;
  String? _lastRecordingPath;

  String _baseBeforeListen = '';
  String? _statusMessage;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.existingDraft != null) {
      _transcriptCtrl.text = widget.existingDraft!.rawTranscript;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_isRecording) {
      if (_useGeminiStt) {
        _recorder.stop();
      } else {
        _deviceSpeech.stop();
      }
    }
    _recorder.dispose();
    _transcriptCtrl.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _elapsedSeconds = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  String _formatElapsed() {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _toggleMic() async {
    if (_isRecording) {
      if (_useGeminiStt) {
        await _stopGeminiRecordingAndTranscribe();
      } else {
        await _deviceSpeech.stop();
        _stopTimer();
        if (mounted) setState(() => _isRecording = false);
      }
      return;
    }

    setState(() {
      _error = null;
      _statusMessage = null;
    });

    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      setState(() {
        _error = 'Microphone permission required';
      });
      return;
    }

    if (_useGeminiStt) {
      await _startGeminiRecording();
    } else {
      await _startDeviceListening();
    }
  }

  Future<void> _startGeminiRecording() async {
    final hasPerm = await _recorder.hasPermission();
    if (!hasPerm) {
      setState(() => _error = 'Microphone permission denied');
      return;
    }
    final tempDir = await getTemporaryDirectory();
    final path = p.join(
      tempDir.path,
      'workout_${DateTime.now().millisecondsSinceEpoch}.m4a',
    );
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        sampleRate: LlmConfig.sttSampleRateHz,
        bitRate: LlmConfig.sttBitRate,
        numChannels: 1,
      ),
      path: path,
    );
    _lastRecordingPath = path;
    _startTimer();
    if (mounted) {
      setState(() {
        _isRecording = true;
        _statusMessage = 'Recording audio';
      });
    }
  }

  Future<void> _stopGeminiRecordingAndTranscribe() async {
    _stopTimer();
    final path = await _recorder.stop() ?? _lastRecordingPath;
    if (mounted) {
      setState(() {
        _isRecording = false;
        _transcribing = true;
        _statusMessage = 'Transcribing audio';
      });
    }
    if (path == null) {
      if (mounted) {
        setState(() {
          _transcribing = false;
          _error = 'No audio captured';
        });
      }
      return;
    }
    _lastRecordingPath = path;
    await _transcribeFile(File(path));
  }

  Future<void> _transcribeFile(File audioFile) async {
    try {
      final transcript =
          await ref.read(geminiClientProvider).transcribeAudio(audioFile);
      if (!mounted) return;
      final existing = _transcriptCtrl.text.trim();
      final combined =
          existing.isEmpty ? transcript : '$existing $transcript';
      setState(() {
        _transcriptCtrl.text = combined;
        _transcriptCtrl.selection = TextSelection.fromPosition(
          TextPosition(offset: combined.length),
        );
        _statusMessage = 'Ready to parse';
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _statusMessage = null;
        });
      }
    } finally {
      if (mounted) setState(() => _transcribing = false);
    }
  }

  Future<void> _startDeviceListening() async {
    if (!_deviceSpeechAvailable) {
      _deviceSpeechAvailable = await _deviceSpeech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            _stopTimer();
            setState(() => _isRecording = false);
          }
        },
        onError: (err) {
          if (!mounted) return;
          _stopTimer();
          setState(() {
            _isRecording = false;
            _error = 'Speech error: ${err.errorMsg}';
          });
        },
      );
    }
    if (!_deviceSpeechAvailable) {
      setState(() {
        _error = 'On-device speech unavailable. Switch to Cloud or type below';
      });
      return;
    }
    _baseBeforeListen = _transcriptCtrl.text.trim();
    _startTimer();
    setState(() {
      _isRecording = true;
      _statusMessage = 'Listening';
    });
    await _deviceSpeech.listen(
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
      ),
      onResult: (result) {
        if (!mounted) return;
        final combined = _baseBeforeListen.isEmpty
            ? result.recognizedWords
            : '$_baseBeforeListen ${result.recognizedWords}';
        _transcriptCtrl.text = combined;
        _transcriptCtrl.selection = TextSelection.fromPosition(
          TextPosition(offset: combined.length),
        );
      },
    );
  }

  Future<void> _parseWithGemini() async {
    final text = _transcriptCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Record or type your workout first');
      return;
    }
    if (_isRecording) {
      await _toggleMic();
      if (_transcriptCtrl.text.trim().isEmpty) return;
    }
    setState(() {
      _parsing = true;
      _error = null;
    });

    try {
      final db = ref.read(databaseProvider);
      final exercises = await db.getAllExercises();
      final matchable = exercises
          .map(
            (e) => MatchableExercise(
              id: e.id,
              name: e.name,
              normalizedName: e.normalizedName,
              aliases: decodeAliases(e.aliasesJson),
            ),
          )
          .toList();

      final bodyLogs = await db.watchBodyCompLogs().first;
      final latestWeightKg =
          bodyLogs.isEmpty ? null : bodyLogs.first.weightKg;
      final memoryMd = await ref.read(memoryServiceProvider).syncFromDatabase();

      final parsed = await ref.read(geminiClientProvider).parseWorkoutTranscript(
            transcript: _transcriptCtrl.text.trim(),
            catalog: matchable,
            userWeightKg: latestWeightKg,
            memoryContext: memoryMd,
          );

      final editable = parsed.exercises.map((d) {
        int? matchedId = d.matchedExerciseId;
        String displayName = d.canonicalName;
        String exType = d.exerciseType;
        if (matchedId == null || !exercises.any((e) => e.id == matchedId)) {
          final fuzzy = matchExerciseByName(d.canonicalName, matchable) ??
              matchExerciseByName(d.rawName, matchable);
          if (fuzzy != null) {
            final matchRow = exercises.firstWhere((e) => e.id == fuzzy.id);
            matchedId = matchRow.id;
            displayName = matchRow.name;
            exType = matchRow.exerciseType;
          } else {
            matchedId = null;
          }
        } else {
          final matchRow = exercises.firstWhere((e) => e.id == matchedId);
          displayName = matchRow.name;
          exType = matchRow.exerciseType;
        }
        return EditableExercise(
          name: displayName,
          exerciseId: matchedId,
          exerciseType: exType,
          notes: d.notes,
          sets: d.sets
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
        );
      }).toList();

      if (!mounted) return;
      final saved = await showWorkoutEditorSheet(
        context,
        ref,
        targetDate: widget.targetDate,
        initialTitle: parsed.sessionTitle,
        initialExercises: editable,
        ambiguities: parsed.ambiguities,
        rawTranscript: _transcriptCtrl.text.trim(),
        initialNotes: parsed.sessionNotes,
        estimatedCaloriesKcal: parsed.estimatedCaloriesKcal,
        caloriesRange: parsed.caloriesRange,
        workoutRating: parsed.workoutRating,
        workoutFeedback: parsed.workoutFeedback,
        existingSessionId: widget.existingDraft?.id,
      );
      if (saved == true && mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
  }

  Future<void> _saveDraft() async {
    final text = _transcriptCtrl.text.trim();
    if (text.isEmpty) return;
    final db = ref.read(databaseProvider);
    final now = DateTime.now();
    final when = DateTime(
      widget.targetDate.year,
      widget.targetDate.month,
      widget.targetDate.day,
      now.hour,
      now.minute,
    );
    await db.saveCompleteWorkout(
      existingSessionId: widget.existingDraft?.id,
      title: 'Voice workout draft',
      startedAt: when,
      entries: const [],
      rawTranscript: text,
      status: 'pending_parse',
    );
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved as offline draft')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final aiCfg = ref.watch(aiConfigProvider).asData?.value;
    if (!_loadedMode && aiCfg != null) {
      _loadedMode = true;
      _useGeminiStt = aiCfg.useGeminiForStt;
    }

    final busy = _transcribing || _parsing;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.existingDraft != null
                        ? 'Retry workout draft'
                        : 'Log workout by voice',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                ChoiceChip(
                  label: Text(_useGeminiStt ? 'Cloud STT' : 'Device STT'),
                  selected: _useGeminiStt,
                  labelStyle: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _useGeminiStt ? AppColors.surface : AppColors.ink,
                  ),
                  onSelected: _isRecording || busy
                      ? null
                      : (v) => setState(() => _useGeminiStt = v),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Example: Bench press 4x8 at 60 kg, incline dumbbell 3x10 at 20 each',
              style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 20),
            Center(
              child: GestureDetector(
                onTap: busy ? null : _toggleMic,
                child: AnimatedContainer(
                  duration: AppMotion.medium,
                  curve: AppMotion.curve,
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: _isRecording
                        ? AppColors.danger
                        : busy
                            ? AppColors.surfaceRaised
                            : AppColors.ink,
                    shape: BoxShape.circle,
                  ),
                  child: _transcribing
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.ink,
                            ),
                          ),
                        )
                      : Icon(
                          _isRecording ? LucideIcons.square : LucideIcons.mic,
                          color: busy ? AppColors.ink : AppColors.surface,
                          size: 28,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                _isRecording
                    ? '${_formatElapsed()} · Tap to stop'
                    : (_statusMessage ?? 'Tap to record'),
                textAlign: TextAlign.center,
                style: monoStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: _isRecording ? AppColors.danger : AppColors.inkMuted,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _transcriptCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Transcript',
                hintText: 'Edit transcript before parsing',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(fontSize: 12, color: AppColors.danger),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_lastRecordingPath != null && _useGeminiStt)
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () {
                              setState(() {
                                _transcribing = true;
                                _error = null;
                              });
                              _transcribeFile(File(_lastRecordingPath!));
                            },
                      icon: const Icon(LucideIcons.refreshCw, size: 14),
                      label: const Text('Retry audio'),
                    ),
                  if (_transcriptCtrl.text.trim().isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _saveDraft,
                      icon: const Icon(LucideIcons.bookmarkPlus, size: 14),
                      label: const Text('Save draft'),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy
                        ? null
                        : () {
                            Navigator.pop(context);
                            showWorkoutEditorSheet(
                              context,
                              ref,
                              targetDate: widget.targetDate,
                              rawTranscript: _transcriptCtrl.text.trim(),
                            );
                          },
                    child: const Text('Manual'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: busy ? null : _parseWithGemini,
                    icon: _parsing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.surface,
                            ),
                          )
                        : const Icon(LucideIcons.arrowUpRight, size: 16),
                    label: Text(
                      _parsing ? 'Parsing' : 'Parse workout',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
