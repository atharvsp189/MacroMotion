import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../app/theme.dart';
import '../../config/llm_config.dart';
import '../../core/ai/gemini_models.dart';
import '../../core/db/app_database.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';

Future<void> showCustomWaterSheet(
  BuildContext context,
  WidgetRef ref, {
  DateTime? targetDate,
}) async {
  final amount = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => const _CustomWaterSheet(),
  );
  if (amount != null) {
    final now = DateTime.now();
    final base = targetDate ?? now;
    final when = DateTime(base.year, base.month, base.day, now.hour, now.minute);
    await ref.read(databaseProvider).addWater(when: when, amountMl: amount);
  }
}

class _CustomWaterSheet extends StatefulWidget {
  const _CustomWaterSheet();

  @override
  State<_CustomWaterSheet> createState() => _CustomWaterSheetState();
}

class _CustomWaterSheetState extends State<_CustomWaterSheet> {
  final _ctrl = TextEditingController(text: '350');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = int.tryParse(_ctrl.text.trim());
    if (v != null && v > 0 && v <= 10000) {
      FocusScope.of(context).unfocus();
      Navigator.pop(context, v);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          const Text(
            'Add water',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Amount (ml)',
              hintText: '500',
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Add water'),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showAddFoodSheet(
  BuildContext context,
  WidgetRef ref, {
  required DateTime targetDate,
  String initialMealType = 'breakfast',
  FoodLog? existingDraft,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _AddFoodSheet(
      targetDate: targetDate,
      initialMealType: existingDraft?.mealType ?? initialMealType,
      existingDraft: existingDraft,
    ),
  );
}

class _AddFoodSheet extends ConsumerStatefulWidget {
  const _AddFoodSheet({
    required this.targetDate,
    required this.initialMealType,
    this.existingDraft,
  });

  final DateTime targetDate;
  final String initialMealType;
  final FoodLog? existingDraft;

  @override
  ConsumerState<_AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends ConsumerState<_AddFoodSheet> {
  int _mode = 0; // 0 = Smart estimate, 1 = Recent, 2 = Manual
  late String _mealType;

  final _aiCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _portionCtrl = TextEditingController(text: '1 serving');
  final _calCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();

  final _picker = ImagePicker();
  final AudioRecorder _recorder = AudioRecorder();
  final SpeechToText _deviceSpeech = SpeechToText();
  String? _photoPath;

  bool _isRecording = false;
  bool _transcribing = false;
  bool _deviceSpeechAvailable = false;
  int _elapsedSeconds = 0;
  Timer? _timer;
  String? _lastRecordingPath;
  String _baseBeforeListen = '';

  bool _loadingAi = false;
  String? _aiError;
  FoodCache? _cacheHit;

  @override
  void initState() {
    super.initState();
    _mealType = widget.initialMealType;
    if (widget.existingDraft != null) {
      _aiCtrl.text = widget.existingDraft!.rawInput.isNotEmpty
          ? widget.existingDraft!.rawInput
          : widget.existingDraft!.itemName;
      _nameCtrl.text = widget.existingDraft!.itemName;
      _portionCtrl.text = widget.existingDraft!.portion;
    }
    _aiCtrl.addListener(_checkCache);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_isRecording) {
      _recorder.stop();
      _deviceSpeech.stop();
    }
    _recorder.dispose();
    _aiCtrl.dispose();
    _nameCtrl.dispose();
    _portionCtrl.dispose();
    _calCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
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

  Future<void> _toggleFoodMic() async {
    final cfg = ref.read(aiConfigProvider).asData?.value;
    final useGeminiStt = cfg?.useGeminiForStt ?? LlmConfig.useGeminiForStt;

    if (_isRecording) {
      _stopTimer();
      if (useGeminiStt) {
        final path = await _recorder.stop() ?? _lastRecordingPath;
        if (!mounted) return;
        setState(() {
          _isRecording = false;
          _transcribing = true;
          _aiError = null;
        });
        if (path == null) {
          setState(() {
            _transcribing = false;
            _aiError = 'No audio captured';
          });
          return;
        }
        try {
          final transcript = await ref
              .read(geminiClientProvider)
              .transcribeAudio(File(path), contextHint: 'food');
          if (!mounted) return;
          final existing = _aiCtrl.text.trim();
          final combined =
              existing.isEmpty ? transcript : '$existing $transcript';
          _aiCtrl.text = combined;
          _aiCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: combined.length),
          );
        } catch (e) {
          if (mounted) setState(() => _aiError = e.toString());
        } finally {
          if (mounted) setState(() => _transcribing = false);
        }
      } else {
        await _deviceSpeech.stop();
        if (mounted) setState(() => _isRecording = false);
      }
      return;
    }

    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      setState(() => _aiError = 'Microphone permission required');
      return;
    }
    setState(() => _aiError = null);

    if (useGeminiStt) {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        setState(() => _aiError = 'Microphone permission denied');
        return;
      }
      final tempDir = await getTemporaryDirectory();
      final path = p.join(
        tempDir.path,
        'food_${DateTime.now().millisecondsSinceEpoch}.m4a',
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
      if (mounted) setState(() => _isRecording = true);
    } else {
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
              _aiError = 'Speech error: ${err.errorMsg}';
            });
          },
        );
      }
      if (!_deviceSpeechAvailable) {
        setState(() => _aiError = 'Speech recognition unavailable on device');
        return;
      }
      _baseBeforeListen = _aiCtrl.text.trim();
      _startTimer();
      setState(() => _isRecording = true);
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
          _aiCtrl.text = combined;
          _aiCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: combined.length),
          );
        },
      );
    }
  }

  Future<void> _checkCache() async {
    final text = _aiCtrl.text.trim();
    if (text.length < 2) {
      if (_cacheHit != null && mounted) setState(() => _cacheHit = null);
      return;
    }
    final hit = await ref.read(databaseProvider).findCachedFood(text);
    if (mounted && hit?.id != _cacheHit?.id) {
      setState(() => _cacheHit = hit);
    }
  }

  DateTime _loggedTimestamp() {
    final now = DateTime.now();
    return DateTime(
      widget.targetDate.year,
      widget.targetDate.month,
      widget.targetDate.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  Future<void> _pickMealPhoto(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _photoPath = picked.path;
      _aiError = null;
    });
  }

  Future<void> _runAiCalculate() async {
    final query = _aiCtrl.text.trim();
    final hasPhoto = _photoPath != null;
    if (!hasPhoto && query.isEmpty) {
      setState(() => _aiError = 'Describe the meal or attach a photo');
      return;
    }
    setState(() {
      _loadingAi = true;
      _aiError = null;
    });
    try {
      final client = ref.read(geminiClientProvider);
      final result = hasPhoto
          ? await client.calculateMealFromPhoto(
              imageFile: File(_photoPath!),
              mealType: _mealType,
              note: query,
            )
          : await client.calculateMeal(
              description: query,
              mealType: _mealType,
            );
      if (!mounted) return;
      final saved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => _MealReviewSheet(
          rawQuery: query.isNotEmpty ? query : 'Meal from photo',
          mealType: _mealType,
          targetDate: widget.targetDate,
          result: result,
          replacingDraftId: widget.existingDraft?.id,
        ),
      );
      if (saved == true && mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _aiError = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  Future<void> _saveAsDraft() async {
    final query = _aiCtrl.text.trim();
    if (query.isEmpty) return;
    final db = ref.read(databaseProvider);
    final when = _loggedTimestamp();
    if (widget.existingDraft != null) {
      await db.updateFoodLog(
        widget.existingDraft!.id,
        FoodLogsCompanion(
          mealType: Value(_mealType),
          rawInput: Value(query),
          itemName: Value(query),
          status: const Value('pending_parse'),
        ),
      );
    } else {
      await db.insertFoodLog(
        FoodLogsCompanion.insert(
          loggedAt: toIsoLocal(when),
          dateKey: toDateKey(when),
          mealType: _mealType,
          rawInput: Value(query),
          status: const Value('pending_parse'),
          itemName: query,
        ),
      );
    }
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved as offline draft')),
      );
    }
  }

  Future<void> _logFromCache(FoodCache item) async {
    final db = ref.read(databaseProvider);
    final when = _loggedTimestamp();
    if (widget.existingDraft != null) {
      await db.updateFoodLog(
        widget.existingDraft!.id,
        FoodLogsCompanion(
          mealType: Value(_mealType),
          itemName: Value(item.itemName),
          portion: Value(item.portion),
          caloriesKcal: Value(item.caloriesKcal),
          proteinG: Value(item.proteinG),
          carbsG: Value(item.carbsG),
          fatG: Value(item.fatG),
          status: const Value('confirmed'),
        ),
      );
    } else {
      await db.insertFoodLog(
        FoodLogsCompanion.insert(
          loggedAt: toIsoLocal(when),
          dateKey: toDateKey(when),
          mealType: _mealType,
          rawInput: Value(item.itemName),
          status: const Value('confirmed'),
          itemName: item.itemName,
          portion: Value(item.portion),
          caloriesKcal: Value(item.caloriesKcal),
          proteinG: Value(item.proteinG),
          carbsG: Value(item.carbsG),
          fatG: Value(item.fatG),
        ),
      );
    }
    await db.upsertFoodCache(
      query: item.normalizedQuery,
      itemName: item.itemName,
      portion: item.portion,
      caloriesKcal: item.caloriesKcal,
      proteinG: item.proteinG,
      carbsG: item.carbsG,
      fatG: item.fatG,
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _saveManual() async {
    final name = _nameCtrl.text.trim();
    final cal = double.tryParse(_calCtrl.text.trim()) ?? 0;
    final p = double.tryParse(_proteinCtrl.text.trim()) ?? 0;
    final c = double.tryParse(_carbsCtrl.text.trim()) ?? 0;
    final f = double.tryParse(_fatCtrl.text.trim()) ?? 0;
    if (name.isEmpty) {
      setState(() => _aiError = 'Enter a food name');
      return;
    }
    final db = ref.read(databaseProvider);
    final when = _loggedTimestamp();
    final portion = _portionCtrl.text.trim().isEmpty
        ? '1 serving'
        : _portionCtrl.text.trim();

    if (widget.existingDraft != null) {
      await db.updateFoodLog(
        widget.existingDraft!.id,
        FoodLogsCompanion(
          mealType: Value(_mealType),
          itemName: Value(name),
          portion: Value(portion),
          caloriesKcal: Value(cal),
          proteinG: Value(p),
          carbsG: Value(c),
          fatG: Value(f),
          status: const Value('confirmed'),
        ),
      );
    } else {
      await db.insertFoodLog(
        FoodLogsCompanion.insert(
          loggedAt: toIsoLocal(when),
          dateKey: toDateKey(when),
          mealType: _mealType,
          rawInput: Value(name),
          status: const Value('confirmed'),
          itemName: name,
          portion: Value(portion),
          caloriesKcal: Value(cal),
          proteinG: Value(p),
          carbsG: Value(c),
          fatG: Value(f),
        ),
      );
    }
    await db.upsertFoodCache(
      query: name,
      itemName: name,
      portion: portion,
      caloriesKcal: cal,
      proteinG: p,
      carbsG: c,
      fatG: f,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cacheAsync = ref.watch(foodCacheProvider);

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
            Text(
              widget.existingDraft != null ? 'Review meal draft' : 'Add meal',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['breakfast', 'lunch', 'dinner', 'snack'].map((m) {
                final selected = _mealType == m;
                return ChoiceChip(
                  label: Text(formatMealLabel(m)),
                  selected: selected,
                  labelStyle: TextStyle(
                    color: selected ? AppColors.surface : AppColors.ink,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _mealType = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            QuietSegmentedControl<int>(
              items: const [
                (value: 0, label: 'Estimate', icon: null),
                (value: 1, label: 'Recent', icon: null),
                (value: 2, label: 'Manual', icon: null),
              ],
              value: _mode,
              onChanged: (v) => setState(() {
                _mode = v;
                _aiError = null;
              }),
            ),
            const SizedBox(height: 16),
            if (_mode == 0) ...[
              TextField(
                controller: _aiCtrl,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: _photoPath != null
                      ? 'Photo note (optional)'
                      : 'What did you eat?',
                  hintText: _photoPath != null
                      ? 'Half portion, olive oil'
                      : '2 eggs, 1 slice toast, peanut butter',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loadingAi || _transcribing
                          ? null
                          : _toggleFoodMic,
                      style: _isRecording
                          ? OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: AppColors.danger),
                              minimumSize: const Size(0, 40),
                            )
                          : OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                      icon: _transcribing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _isRecording
                                  ? LucideIcons.square
                                  : LucideIcons.mic,
                              size: 16,
                            ),
                      label: Text(
                        _isRecording
                            ? _formatElapsed()
                            : (_transcribing ? 'Processing' : 'Speak'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loadingAi || _isRecording || _transcribing
                          ? null
                          : () => _pickMealPhoto(ImageSource.camera),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(LucideIcons.camera, size: 16),
                      label: const Text('Camera'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loadingAi || _isRecording || _transcribing
                          ? null
                          : () => _pickMealPhoto(ImageSource.gallery),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(LucideIcons.image, size: 16),
                      label: const Text('Gallery'),
                    ),
                  ),
                ],
              ),
              if (_photoPath != null) ...[
                const SizedBox(height: 12),
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      child: Image.file(
                        File(_photoPath!),
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => setState(() => _photoPath = null),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            LucideIcons.x,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (_photoPath == null && _cacheHit != null) ...[
                const SizedBox(height: 12),
                MinimalCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  color: AppColors.surfaceRaised,
                  onTap: () => _logFromCache(_cacheHit!),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.history,
                        size: 16,
                        color: AppColors.inkSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_cacheHit!.itemName} · ${formatNumber(_cacheHit!.caloriesKcal, decimals: 0)} kcal',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Log',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_aiError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _aiError!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.danger,
                  ),
                ),
                if (_aiCtrl.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _saveAsDraft,
                    icon: const Icon(LucideIcons.bookmarkPlus, size: 16),
                    label: const Text('Save offline draft'),
                  ),
                ],
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: (_loadingAi || _isRecording || _transcribing)
                      ? null
                      : _runAiCalculate,
                  icon: _loadingAi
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
                    _loadingAi
                        ? (_photoPath != null
                            ? 'Analyzing photo'
                            : 'Estimating macros')
                        : (_photoPath != null
                            ? 'Estimate from photo'
                            : 'Estimate macros'),
                  ),
                ),
              ),
            ] else if (_mode == 1) ...[
              cacheAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return const EmptyState(
                      icon: LucideIcons.history,
                      title: 'No recent foods',
                      subtitle: 'Logged items appear here for quick reuse',
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: SingleChildScrollView(
                      child: GroupedCard(
                        children: items.map((item) {
                          return InkWell(
                            onTap: () => _logFromCache(item),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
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
                                  const SizedBox(width: 12),
                                  Text(
                                    '${formatNumber(item.caloriesKcal, decimals: 0)} kcal',
                                    style: monoStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error: $e'),
              ),
            ] else ...[
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Food name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _portionCtrl,
                decoration: const InputDecoration(labelText: 'Portion'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _calCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Calories'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _proteinCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Protein (g)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _carbsCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Carbs (g)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _fatCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Fat (g)'),
                    ),
                  ),
                ],
              ),
              if (_aiError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _aiError!,
                  style: const TextStyle(fontSize: 12, color: AppColors.danger),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saveManual,
                  child: const Text('Save food'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MealReviewSheet extends ConsumerStatefulWidget {
  const _MealReviewSheet({
    required this.rawQuery,
    required this.mealType,
    required this.targetDate,
    required this.result,
    this.replacingDraftId,
  });

  final String rawQuery;
  final String mealType;
  final DateTime targetDate;
  final ParsedMealResult result;
  final int? replacingDraftId;

  @override
  ConsumerState<_MealReviewSheet> createState() => _MealReviewSheetState();
}

class _MealReviewSheetState extends ConsumerState<_MealReviewSheet> {
  late List<ParsedMealItem> _items;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _items = List<ParsedMealItem>.from(widget.result.items);
  }

  Future<void> _editItem(int index) async {
    final item = _items[index];
    String name = item.itemName;
    String cal = formatNumber(item.caloriesKcal, decimals: 0);
    String p = formatNumber(item.proteinG, decimals: 0);
    String c = formatNumber(item.carbsG, decimals: 0);
    String f = formatNumber(item.fatG, decimals: 0);

    final updated = await showDialog<ParsedMealItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit item'),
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
                decoration: const InputDecoration(labelText: 'Calories (kcal)'),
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
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              item.copyWith(
                itemName: name.trim().isEmpty ? item.itemName : name.trim(),
                caloriesKcal: double.tryParse(cal.trim()) ?? item.caloriesKcal,
                proteinG: double.tryParse(p.trim()) ?? item.proteinG,
                carbsG: double.tryParse(c.trim()) ?? item.carbsG,
                fatG: double.tryParse(f.trim()) ?? item.fatG,
              ),
            ),
            child: const Text('Apply'),
          ),
        ],
      ),
    );

    if (updated != null && mounted) {
      setState(() => _items[index] = updated);
    }
  }

  Future<void> _confirmSave() async {
    if (_items.isEmpty) return;
    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    final now = DateTime.now();
    final when = DateTime(
      widget.targetDate.year,
      widget.targetDate.month,
      widget.targetDate.day,
      now.hour,
      now.minute,
      now.second,
    );

    if (widget.replacingDraftId != null) {
      await db.deleteFoodLog(widget.replacingDraftId!);
    }

    for (final item in _items) {
      await db.insertFoodLog(
        FoodLogsCompanion.insert(
          loggedAt: toIsoLocal(when),
          dateKey: toDateKey(when),
          mealType: widget.mealType,
          rawInput: Value(widget.rawQuery),
          status: const Value('confirmed'),
          itemName: item.itemName,
          portion: Value(item.portion),
          caloriesKcal: Value(item.caloriesKcal),
          proteinG: Value(item.proteinG),
          carbsG: Value(item.carbsG),
          fatG: Value(item.fatG),
          aiNotes: Value(item.notes),
        ),
      );
      await db.upsertFoodCache(
        query: item.itemName,
        itemName: item.itemName,
        portion: item.portion,
        caloriesKcal: item.caloriesKcal,
        proteinG: item.proteinG,
        carbsG: item.carbsG,
        fatG: item.fatG,
      );
    }

    if (_items.length == 1) {
      final only = _items.first;
      await db.upsertFoodCache(
        query: widget.rawQuery,
        itemName: only.itemName,
        portion: only.portion,
        caloriesKcal: only.caloriesKcal,
        proteinG: only.proteinG,
        carbsG: only.carbsG,
        fatG: only.fatG,
      );
    }

    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final totalCal = _items.fold<double>(0, (s, e) => s + e.caloriesKcal);
    final totalP = _items.fold<double>(0, (s, e) => s + e.proteinG);
    final totalC = _items.fold<double>(0, (s, e) => s + e.carbsG);
    final totalF = _items.fold<double>(0, (s, e) => s + e.fatG);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            const Text(
              'Review meal',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            if (widget.result.assumptions.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                widget.result.assumptions,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.inkMuted,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 12),
            MinimalCard(
              color: AppColors.surfaceRaised,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _TotalStat(
                    'Calories',
                    '${formatNumber(totalCal, decimals: 0)} kcal',
                  ),
                  _TotalStat(
                    'Protein',
                    '${formatNumber(totalP, decimals: 0)}g',
                  ),
                  _TotalStat('Carbs', '${formatNumber(totalC, decimals: 0)}g'),
                  _TotalStat('Fat', '${formatNumber(totalF, decimals: 0)}g'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(
                child: GroupedCard(
                  children: _items.asMap().entries.map((entry) {
                    final i = entry.key;
                    final item = entry.value;
                    return InkWell(
                      onTap: () => _editItem(i),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.itemName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14,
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
                            Text(
                              formatNumber(item.caloriesKcal, decimals: 0),
                              style: monoStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                LucideIcons.x,
                                size: 16,
                                color: AppColors.inkMuted,
                              ),
                              onPressed: () =>
                                  setState(() => _items.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving || _items.isEmpty ? null : _confirmSave,
                child: Text(
                  'Save ${_items.length} item${_items.length == 1 ? '' : 's'}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalStat extends StatelessWidget {
  const _TotalStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: monoStyle(
            fontWeight: FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
