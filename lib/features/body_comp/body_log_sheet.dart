import 'dart:io';

import 'package:drift/drift.dart' show Value;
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

Future<void> showBodyLogSheet(
  BuildContext context,
  WidgetRef ref, {
  DateTime? targetDate,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _BodyLogSheet(targetDate: targetDate ?? DateTime.now()),
  );
}

class _PendingAttachment {
  const _PendingAttachment({
    required this.tempPath,
    required this.type,
  });

  final String tempPath;
  final String type; // 'report' | 'progress'
}

class _BodyLogSheet extends ConsumerStatefulWidget {
  const _BodyLogSheet({required this.targetDate});

  final DateTime targetDate;

  @override
  ConsumerState<_BodyLogSheet> createState() => _BodyLogSheetState();
}

class _BodyLogSheetState extends ConsumerState<_BodyLogSheet> {
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _bfCtrl = TextEditingController();
  final _muscleCtrl = TextEditingController();
  final _visceralCtrl = TextEditingController();
  final _bmrCtrl = TextEditingController();
  final _waterCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  final _picker = ImagePicker();
  final _pendingAttachments = <_PendingAttachment>[];

  late DateTime _date;
  String _source = 'manual';
  bool _loadedHeight = false;
  bool _saving = false;
  bool _scanning = false;
  String? _scanStatus;
  bool _scanOk = false;
  double _liveBmi = 0;

  @override
  void initState() {
    super.initState();
    _date = widget.targetDate;
    _weightCtrl.addListener(_recalcBmi);
    _heightCtrl.addListener(_recalcBmi);
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    _bfCtrl.dispose();
    _muscleCtrl.dispose();
    _visceralCtrl.dispose();
    _bmrCtrl.dispose();
    _waterCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _recalcBmi() {
    final w = double.tryParse(_weightCtrl.text.trim()) ?? 0;
    final h = double.tryParse(_heightCtrl.text.trim()) ?? 0;
    final bmi = calculateBmi(weightKg: w, heightCm: h);
    if ((bmi - _liveBmi).abs() > 0.01 && mounted) {
      setState(() => _liveBmi = bmi);
    }
  }

  Future<void> _pickPhoto({
    required ImageSource source,
    required String type,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1800,
      maxHeight: 1800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _pendingAttachments.add(
        _PendingAttachment(tempPath: picked.path, type: type),
      );
    });
  }

  Future<void> _scanInBodyReport(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 90,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _pendingAttachments.add(
        _PendingAttachment(tempPath: picked.path, type: 'report'),
      );
      _scanning = true;
      _scanStatus = 'Reading report';
      _scanOk = true;
      _source = 'inbody';
    });

    try {
      final parsed = await ref
          .read(geminiClientProvider)
          .parseInBodyReport(File(picked.path));
      if (!mounted) return;
      setState(() {
        if (parsed.weightKg != null) {
          _weightCtrl.text = formatNumber(parsed.weightKg!);
        }
        if (parsed.heightCm != null) {
          _heightCtrl.text = formatNumber(parsed.heightCm!);
        }
        if (parsed.bodyFatPct != null) {
          _bfCtrl.text = formatNumber(parsed.bodyFatPct!);
        }
        if (parsed.skeletalMuscleKg != null) {
          _muscleCtrl.text = formatNumber(parsed.skeletalMuscleKg!);
        }
        if (parsed.visceralFatLevel != null) {
          _visceralCtrl.text = formatNumber(parsed.visceralFatLevel!);
        }
        if (parsed.bmrKcal != null) {
          _bmrCtrl.text = formatNumber(parsed.bmrKcal!, decimals: 0);
        }
        if (parsed.bodyWaterPct != null) {
          _waterCtrl.text = formatNumber(parsed.bodyWaterPct!);
        }
        if (parsed.measuredDate != null) {
          _date = dateFromKey(parsed.measuredDate!);
        }
        if (parsed.notes.isNotEmpty) {
          _notesCtrl.text = _notesCtrl.text.trim().isEmpty
              ? parsed.notes
              : '${_notesCtrl.text.trim()}\n${parsed.notes}';
        }
        _scanStatus = 'Fields filled from report. Review before saving';
        _scanOk = true;
      });
      _recalcBmi();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanStatus = e.toString();
        _scanOk = false;
      });
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  double? _optDouble(TextEditingController c) {
    final t = c.text.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  Future<void> _save() async {
    final weight = double.tryParse(_weightCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    if (weight == null || weight <= 0 || height == null || height <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter valid weight (kg) and height (cm)'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final backup = ref.read(backupServiceProvider);
      final now = DateTime.now();
      final when = DateTime(
        _date.year,
        _date.month,
        _date.day,
        now.hour,
        now.minute,
        now.second,
      );
      final bmi = calculateBmi(weightKg: weight, heightCm: height);

      final logId = await db.insertBodyCompLog(
        BodyCompLogsCompanion.insert(
          measuredAt: toIsoLocal(when),
          dateKey: toDateKey(when),
          heightCm: height,
          weightKg: weight,
          bmi: bmi,
          bodyFatPct: Value(_optDouble(_bfCtrl)),
          skeletalMuscleKg: Value(_optDouble(_muscleCtrl)),
          visceralFatLevel: Value(_optDouble(_visceralCtrl)),
          bmrKcal: Value(_optDouble(_bmrCtrl)),
          bodyWaterPct: Value(_optDouble(_waterCtrl)),
          source: Value(_source),
          notes: Value(_notesCtrl.text.trim()),
        ),
      );

      final attachDir = await backup.attachmentsDirectory();
      for (final att in _pendingAttachments) {
        final ext = p.extension(att.tempPath).isEmpty
            ? '.jpg'
            : p.extension(att.tempPath);
        final fileName = '${const Uuid().v4()}$ext';
        final target = File(p.join(attachDir.path, fileName));
        await File(att.tempPath).copy(target.path);
        await db.addBodyAttachment(
          logId: logId,
          fileName: fileName,
          attachmentType: att.type,
        );
      }

      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).asData?.value;
    if (!_loadedHeight && profile != null) {
      _loadedHeight = true;
      _heightCtrl.text = formatNumber(profile.heightCm);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Log body'),
        leading: IconButton(
          icon: const Icon(LucideIcons.x, size: 20),
          onPressed: () => Navigator.pop(context),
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
          MinimalCard(
            color: AppColors.surfaceRaised,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      LucideIcons.scanLine,
                      size: 16,
                      color: AppColors.inkSecondary,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Scan InBody report',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Upload a sheet photo to auto-fill weight, body fat, muscle, visceral fat, BMR, and water',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _scanning
                            ? null
                            : () => _scanInBodyReport(ImageSource.camera),
                        icon: _scanning
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.surface,
                                ),
                              )
                            : const Icon(LucideIcons.camera, size: 15),
                        label: const Text('Camera'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _scanning
                            ? null
                            : () => _scanInBodyReport(ImageSource.gallery),
                        icon: const Icon(LucideIcons.image, size: 15),
                        label: const Text('Upload'),
                      ),
                    ),
                  ],
                ),
                if (_scanStatus != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _scanStatus!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _scanOk ? AppColors.success : AppColors.danger,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 7)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _date = picked);
                    }
                  },
                  icon: const Icon(LucideIcons.calendar, size: 15),
                  label: Text(formatDisplayDate(_date)),
                ),
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: _source,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 'manual', child: Text('Manual')),
                  DropdownMenuItem(value: 'inbody', child: Text('InBody')),
                  DropdownMenuItem(
                    value: 'smart_scale',
                    child: Text('Smart scale'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _source = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _weightCtrl,
                  style: monoStyle(fontSize: 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Weight (kg)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _heightCtrl,
                  style: monoStyle(fontSize: 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Height (cm)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceRaised,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Text(
                  'BMI',
                  style: TextStyle(fontSize: 13, color: AppColors.inkSecondary),
                ),
                const Spacer(),
                Text(
                  _liveBmi > 0
                      ? '${_liveBmi.toStringAsFixed(1)} · ${bmiCategory(_liveBmi)}'
                      : '—',
                  style: monoStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SectionLabel('Scale & InBody metrics (optional)'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _bfCtrl,
                  style: monoStyle(fontSize: 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Body fat (%)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _muscleCtrl,
                  style: monoStyle(fontSize: 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'Muscle mass (kg)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _visceralCtrl,
                  style: monoStyle(fontSize: 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Visceral fat'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _bmrCtrl,
                  style: monoStyle(fontSize: 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'BMR (kcal)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _waterCtrl,
            style: monoStyle(fontSize: 14),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Body water (%)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: 24),
          const SectionLabel('Attachments'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pickPhoto(
                  source: ImageSource.gallery,
                  type: 'report',
                ),
                icon: const Icon(LucideIcons.fileText, size: 15),
                label: const Text('Report'),
              ),
              OutlinedButton.icon(
                onPressed: () => _pickPhoto(
                  source: ImageSource.camera,
                  type: 'report',
                ),
                icon: const Icon(LucideIcons.camera, size: 15),
                label: const Text('Scan'),
              ),
              OutlinedButton.icon(
                onPressed: () => _pickPhoto(
                  source: ImageSource.gallery,
                  type: 'progress',
                ),
                icon: const Icon(LucideIcons.image, size: 15),
                label: const Text('Progress photo'),
              ),
            ],
          ),
          if (_pendingAttachments.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _pendingAttachments.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final att = _pendingAttachments[i];
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppRadius.control),
                        child: Image.file(
                          File(att.tempPath),
                          width: 84,
                          height: 84,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => setState(
                            () => _pendingAttachments.removeAt(i),
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(4),
                            child: const Icon(
                              LucideIcons.x,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
