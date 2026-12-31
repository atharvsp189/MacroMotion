import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../app/theme.dart';
import '../../core/db/app_database.dart';
import '../../core/db/seed_exercises.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';

String? _preloadedGifUrlFor(Exercise exercise) {
  for (final seed in kSeedExercises) {
    if (normalizeText(seed.name) == exercise.normalizedName) {
      return seed.formMediaUrl;
    }
  }
  return null;
}

Future<void> showExerciseFormPreviewSheet(
  BuildContext context,
  WidgetRef ref, {
  required int exerciseId,
}) async {
  final all = await ref.read(databaseProvider).getAllExercises();
  final match = all.where((e) => e.id == exerciseId).toList();
  if (match.isEmpty || !context.mounted) return;
  final ex = match.first;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Text(
              ex.name,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${ex.muscleGroup} · ${ex.equipment}',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 16),
            ExerciseFormGuideCard(initialExercise: ex),
          ],
        ),
      ),
    ),
  );
}

class ExerciseFormGuideCard extends ConsumerStatefulWidget {
  const ExerciseFormGuideCard({
    super.key,
    required this.initialExercise,
    this.onUpdated,
  });

  final Exercise initialExercise;
  final ValueChanged<Exercise>? onUpdated;

  @override
  ConsumerState<ExerciseFormGuideCard> createState() =>
      _ExerciseFormGuideCardState();
}

class _ExerciseFormGuideCardState extends ConsumerState<ExerciseFormGuideCard> {
  final _picker = ImagePicker();
  late Exercise _exercise;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _exercise = widget.initialExercise;
  }

  Future<void> _reloadExercise() async {
    final list = await ref.read(databaseProvider).getAllExercises();
    final found = list.where((e) => e.id == _exercise.id).toList();
    if (found.isNotEmpty && mounted) {
      setState(() => _exercise = found.first);
      widget.onUpdated?.call(found.first);
    }
  }

  Future<void> _uploadLocalGif() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final backup = ref.read(backupServiceProvider);
      final dir = await backup.attachmentsDirectory();
      final ext = p.extension(picked.path).toLowerCase();
      final safeExt = ext.isEmpty ? '.gif' : ext;
      final fileName = 'form_${const Uuid().v4()}$safeExt';
      await File(picked.path).copy(p.join(dir.path, fileName));

      final prevLocal = _exercise.formMediaFileName;
      await ref.read(databaseProvider).updateExerciseFormMedia(
            exerciseId: _exercise.id,
            formMediaFileName: fileName,
          );
      if (prevLocal != null && prevLocal != fileName) {
        final oldFile = await backup.resolveAttachmentFile(prevLocal);
        if (await oldFile.exists()) await oldFile.delete();
      }
      await _reloadExercise();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editGifUrl() async {
    String urlText = _exercise.formMediaUrl ?? '';
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exercise GIF URL'),
        content: TextFormField(
          initialValue: urlText,
          onChanged: (v) => urlText = v,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Direct GIF or image URL',
            hintText: 'https://.../exercise.gif',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final trimmed = urlText.trim();
      final preloadedUrl = _preloadedGifUrlFor(_exercise);
      await ref.read(databaseProvider).updateExerciseFormMedia(
            exerciseId: _exercise.id,
            formMediaUrl:
                trimmed.isEmpty ? preloadedUrl : trimmed,
            clearUrl: trimmed.isEmpty && preloadedUrl == null,
            clearLocalFile: trimmed.isNotEmpty,
          );
      await _reloadExercise();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetToPreloaded(String preloadedUrl) async {
    setState(() => _busy = true);
    try {
      final prevLocal = _exercise.formMediaFileName;
      await ref.read(databaseProvider).updateExerciseFormMedia(
            exerciseId: _exercise.id,
            formMediaUrl: preloadedUrl,
            clearLocalFile: true,
          );
      if (prevLocal != null) {
        final oldFile = await ref
            .read(backupServiceProvider)
            .resolveAttachmentFile(prevLocal);
        if (await oldFile.exists()) await oldFile.delete();
      }
      await _reloadExercise();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeMedia() async {
    setState(() => _busy = true);
    try {
      final prevLocal = _exercise.formMediaFileName;
      await ref.read(databaseProvider).updateExerciseFormMedia(
            exerciseId: _exercise.id,
            clearLocalFile: true,
            clearUrl: true,
          );
      if (prevLocal != null) {
        final oldFile = await ref
            .read(backupServiceProvider)
            .resolveAttachmentFile(prevLocal);
        if (await oldFile.exists()) await oldFile.delete();
      }
      await _reloadExercise();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasLocal = _exercise.formMediaFileName != null &&
        _exercise.formMediaFileName!.isNotEmpty;
    final hasUrl =
        _exercise.formMediaUrl != null && _exercise.formMediaUrl!.isNotEmpty;
    final hasMedia = hasLocal || hasUrl;

    final preloadedUrl = _preloadedGifUrlFor(_exercise);
    final isPreloadedExercise = preloadedUrl != null;
    final isOverridden = isPreloadedExercise &&
        (hasLocal || _exercise.formMediaUrl != preloadedUrl);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Form guide'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          height: 220,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
          child: hasLocal
              ? FutureBuilder<File>(
                  future: ref
                      .read(backupServiceProvider)
                      .resolveAttachmentFile(_exercise.formMediaFileName!),
                  builder: (ctx, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    final file = snap.data;
                    if (file == null || !file.existsSync()) {
                      return _placeholder('Local GIF file missing');
                    }
                    return Image.file(
                      file,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) =>
                          _placeholder('Could not render GIF'),
                    );
                  },
                )
              : hasUrl
                  ? Image.network(
                      _exercise.formMediaUrl!,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      loadingBuilder: (ctx, child, progress) {
                        if (progress == null) return child;
                        return const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      },
                      errorBuilder: (_, _, _) => _placeholder(
                        'Unable to load GIF (check connection or upload locally)',
                      ),
                    )
                  : _placeholder('No form GIF attached'),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : _uploadLocalGif,
              icon: const Icon(LucideIcons.imagePlus, size: 15),
              label: Text(hasLocal ? 'Replace GIF' : 'Upload GIF'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _editGifUrl,
              icon: const Icon(LucideIcons.link, size: 15),
              label: const Text('GIF URL'),
            ),
            if (isPreloadedExercise && isOverridden)
              TextButton(
                onPressed:
                    _busy ? null : () => _resetToPreloaded(preloadedUrl),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.inkSecondary,
                ),
                child: const Text('Reset default'),
              )
            else if (!isPreloadedExercise && hasMedia)
              TextButton(
                onPressed: _busy ? null : _removeMedia,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: const Text('Remove'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _placeholder(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.playCircle,
              size: 28,
              color: AppColors.inkMuted,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
