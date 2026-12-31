import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/security/ai_config_store.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _picker = ImagePicker();
  String? _avatarFileName;

  final _calCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _waterCtrl = TextEditingController();

  final _apiKeyCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _sttModelCtrl = TextEditingController();

  bool _loadedProfile = false;
  bool _loadedGoals = false;
  bool _loadedAi = false;
  bool _obscureKey = true;
  bool _useGeminiForStt = true;
  String _keySourceLabel = 'Not set';
  bool _hasKey = false;
  bool _testingAi = false;
  bool _busyBackup = false;
  String? _aiStatus;
  bool _aiStatusOk = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _heightCtrl.dispose();
    _calCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _waterCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _sttModelCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : AppColors.ink,
      ),
    );
  }

  Future<void> _pickAvatar(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final backup = ref.read(backupServiceProvider);
    final dir = await backup.attachmentsDirectory();
    final ext =
        p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
    final fileName = 'avatar_${const Uuid().v4()}$ext';
    await File(picked.path).copy(p.join(dir.path, fileName));

    final prev = _avatarFileName;
    final height = double.tryParse(_heightCtrl.text.trim()) ?? 175.0;
    await ref.read(databaseProvider).updateProfile(
          name: _nameCtrl.text,
          heightCm: height,
          avatarFileName: fileName,
        );
    if (prev != null && prev != fileName) {
      final oldFile = await backup.resolveAttachmentFile(prev);
      if (await oldFile.exists()) await oldFile.delete();
    }
    if (mounted) {
      setState(() => _avatarFileName = fileName);
      _showSnack('Profile photo updated');
    }
  }

  Future<void> _removeAvatar() async {
    final prev = _avatarFileName;
    final height = double.tryParse(_heightCtrl.text.trim()) ?? 175.0;
    await ref.read(databaseProvider).updateProfile(
          name: _nameCtrl.text,
          heightCm: height,
          clearAvatar: true,
        );
    if (prev != null) {
      final oldFile =
          await ref.read(backupServiceProvider).resolveAttachmentFile(prev);
      if (await oldFile.exists()) await oldFile.delete();
    }
    if (mounted) {
      setState(() => _avatarFileName = null);
      _showSnack('Profile photo removed');
    }
  }

  Future<void> _saveProfile() async {
    final height = double.tryParse(_heightCtrl.text.trim());
    if (height == null || height < 50 || height > 260) {
      _showSnack('Enter a height between 50 and 260 cm', isError: true);
      return;
    }
    await ref.read(databaseProvider).updateProfile(
          name: _nameCtrl.text,
          heightCm: height,
        );
    _showSnack('Profile saved');
  }

  Future<void> _saveGoals() async {
    final cal = double.tryParse(_calCtrl.text.trim());
    final protein = double.tryParse(_proteinCtrl.text.trim());
    final carbs = double.tryParse(_carbsCtrl.text.trim());
    final fat = double.tryParse(_fatCtrl.text.trim());
    final water = int.tryParse(_waterCtrl.text.trim());
    if (cal == null ||
        protein == null ||
        carbs == null ||
        fat == null ||
        water == null ||
        cal <= 0 ||
        water <= 0) {
      _showSnack('Enter positive numbers for all goals', isError: true);
      return;
    }
    await ref.read(databaseProvider).saveNutrientGoal(
          effectiveDate: toDateKey(DateTime.now()),
          caloriesKcal: cal,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
          waterMl: water,
        );
    _showSnack('Daily goals updated');
  }

  Future<void> _saveAiConfig() async {
    final store = ref.read(aiConfigStoreProvider);
    await store.saveApiKey(_apiKeyCtrl.text);
    await store.saveModel(_modelCtrl.text);
    await store.saveSttModel(_sttModelCtrl.text);
    await store.saveUseGeminiForStt(_useGeminiForStt);
    ref.invalidate(aiConfigProvider);
    final updated = await store.load();
    if (!mounted) return;
    setState(() {
      _keySourceLabel = updated.keySourceLabel;
      _hasKey = updated.hasKey;
      _aiStatus = updated.hasKey
          ? 'Saved · ${updated.keySourceLabel}'
          : 'API key cleared';
      _aiStatusOk = updated.hasKey;
    });
    _showSnack('Model settings saved');
  }

  Future<void> _testAi() async {
    setState(() {
      _testingAi = true;
      _aiStatus = null;
    });
    try {
      final store = ref.read(aiConfigStoreProvider);
      if (_apiKeyCtrl.text.trim().isNotEmpty) {
        await store.saveApiKey(_apiKeyCtrl.text);
      }
      await store.saveModel(_modelCtrl.text);
      await store.saveSttModel(_sttModelCtrl.text);
      await store.saveUseGeminiForStt(_useGeminiForStt);
      ref.invalidate(aiConfigProvider);

      final ok = await ref.read(geminiClientProvider).testConnection();
      final cfg = await store.load();
      if (!mounted) return;
      setState(() {
        _keySourceLabel = cfg.keySourceLabel;
        _hasKey = cfg.hasKey;
        _aiStatus = ok
            ? 'Connected (${cfg.model})'
            : 'Unexpected response from Gemini';
        _aiStatusOk = ok;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiStatus = e.toString();
        _aiStatusOk = false;
      });
    } finally {
      if (mounted) setState(() => _testingAi = false);
    }
  }

  Future<void> _runBackupAction(
    Future<void> Function() action,
    String okMsg,
  ) async {
    setState(() => _busyBackup = true);
    try {
      await action();
      _showSnack(okMsg);
    } catch (e) {
      _showSnack('Action failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _confirmAndRestore() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text(
          'This replaces all current food, workout, body composition, and photo data on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Choose ZIP'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busyBackup = true);
    try {
      final restored =
          await ref.read(backupServiceProvider).pickAndRestoreZipBackup();
      if (restored) {
        ref.invalidate(allWorkoutsDetailProvider);
        ref.invalidate(allGoalsHistoryProvider);
        _showSnack('Backup restored');
      }
    } catch (e) {
      _showSnack('Restore failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);
    final goalAsync = ref.watch(activeGoalTodayProvider);
    final aiAsync = ref.watch(aiConfigProvider);

    profileAsync.whenData((p) {
      if (!_loadedProfile && p != null) {
        _loadedProfile = true;
        _nameCtrl.text = p.name;
        _heightCtrl.text = formatNumber(p.heightCm);
        _avatarFileName = p.avatarFileName;
      }
    });

    goalAsync.whenData((g) {
      if (!_loadedGoals && g != null) {
        _loadedGoals = true;
        _calCtrl.text = formatNumber(g.caloriesKcal, decimals: 0);
        _proteinCtrl.text = formatNumber(g.proteinG, decimals: 0);
        _carbsCtrl.text = formatNumber(g.carbsG, decimals: 0);
        _fatCtrl.text = formatNumber(g.fatG, decimals: 0);
        _waterCtrl.text = g.waterMl.toString();
      }
    });

    aiAsync.whenData((cfg) {
      if (!_loadedAi) {
        _loadedAi = true;
        _apiKeyCtrl.text =
            cfg.keySource == ApiKeySource.settings ? cfg.apiKey : '';
        _modelCtrl.text = cfg.model;
        _sttModelCtrl.text = cfg.sttModel;
        _useGeminiForStt = cfg.useGeminiForStt;
        _keySourceLabel = cfg.keySourceLabel;
        _hasKey = cfg.hasKey;
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronLeft, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          const SectionLabel('Profile'),
          const SizedBox(height: 8),
          MinimalCard(
            child: Column(
              children: [
                Row(
                  children: [
                    _AvatarPreview(
                      fileName: _avatarFileName,
                      name: _nameCtrl.text,
                      radius: 28,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _pickAvatar(ImageSource.camera),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            icon: const Icon(LucideIcons.camera, size: 14),
                            label: const Text('Camera'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _pickAvatar(ImageSource.gallery),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            icon: const Icon(LucideIcons.image, size: 14),
                            label: const Text('Gallery'),
                          ),
                          if (_avatarFileName != null)
                            TextButton(
                              onPressed: _removeAvatar,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.danger,
                              ),
                              child: const Text('Remove'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _heightCtrl,
                  style: monoStyle(fontSize: 14),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Default height (cm)',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saveProfile,
                    child: const Text('Save profile'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          const SectionLabel('Daily goals'),
          const SizedBox(height: 8),
          MinimalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Updates take effect today so past calendar days keep their original targets.',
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
                      child: TextField(
                        controller: _calCtrl,
                        style: monoStyle(fontSize: 14),
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Calories (kcal)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _waterCtrl,
                        style: monoStyle(fontSize: 14),
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Water (ml)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _proteinCtrl,
                        style: monoStyle(fontSize: 14),
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Protein (g)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _carbsCtrl,
                        style: monoStyle(fontSize: 14),
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Carbs (g)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _fatCtrl,
                        style: monoStyle(fontSize: 14),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Fat (g)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saveGoals,
                    child: const Text('Save goals'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          const SectionLabel('Gemini & speech'),
          const SizedBox(height: 8),
          MinimalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PillBadge(
                  label: _hasKey ? _keySourceLabel : 'No API key added',
                  color: _hasKey ? AppColors.success : AppColors.warning,
                  background: _hasKey
                      ? AppColors.successTint
                      : AppColors.warningTint,
                  dotColor: _hasKey ? AppColors.success : AppColors.warning,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _apiKeyCtrl,
                  obscureText: _obscureKey,
                  decoration: InputDecoration(
                    labelText: _hasKey ? 'Gemini API key' : 'Add Gemini API key',
                    hintText: 'Paste your API key',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureKey ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 16,
                        color: AppColors.inkMuted,
                      ),
                      onPressed: () =>
                          setState(() => _obscureKey = !_obscureKey),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Stored encrypted on-device',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _modelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'LLM model',
                    hintText: AiConfigStore.defaultModel,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _sttModelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Speech-to-text model',
                    hintText: AiConfigStore.defaultSttModel,
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Use Gemini for voice transcription',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text(
                    'Turn off to use the Android speech recognizer',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),
                  value: _useGeminiForStt,
                  onChanged: (v) => setState(() => _useGeminiForStt = v),
                ),
                if (_aiStatus != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        _aiStatusOk
                            ? LucideIcons.circleCheck
                            : LucideIcons.circleAlert,
                        size: 16,
                        color:
                            _aiStatusOk ? AppColors.success : AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _aiStatus!,
                          style: TextStyle(
                            fontSize: 12,
                            color: _aiStatusOk
                                ? AppColors.success
                                : AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _testingAi ? null : _testAi,
                        child: _testingAi
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Test'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _saveAiConfig,
                        child: const Text('Save key'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          const SectionLabel('Data & backup'),
          const SizedBox(height: 8),
          GroupedCard(
            dividerIndent: 52,
            children: [
              ListTile(
                leading: const Icon(LucideIcons.messageSquare, size: 18),
                title: const Text('Coach & notes'),
                subtitle: const Text('Goals, preferences, and saved context'),
                trailing: const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
                onTap: () => context.push('/memory'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.utensils, size: 18),
                title: const Text('Export nutrition CSV'),
                trailing: const Icon(
                  LucideIcons.share,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
                onTap: _busyBackup
                    ? null
                    : () => _runBackupAction(
                          ref.read(backupServiceProvider).shareNutritionCsv,
                          'Nutrition CSV exported',
                        ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.dumbbell, size: 18),
                title: const Text('Export workouts CSV'),
                trailing: const Icon(
                  LucideIcons.share,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
                onTap: _busyBackup
                    ? null
                    : () => _runBackupAction(
                          ref.read(backupServiceProvider).shareWorkoutsCsv,
                          'Workouts CSV exported',
                        ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.scale, size: 18),
                title: const Text('Export body composition CSV'),
                trailing: const Icon(
                  LucideIcons.share,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
                onTap: _busyBackup
                    ? null
                    : () => _runBackupAction(
                          ref.read(backupServiceProvider).shareBodyCompCsv,
                          'Body composition CSV exported',
                        ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.archive, size: 18),
                title: const Text('Create backup (ZIP)'),
                subtitle: const Text('Includes logs, notes, and photos'),
                trailing: const Icon(
                  LucideIcons.share,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
                onTap: _busyBackup
                    ? null
                    : () => _runBackupAction(
                          ref.read(backupServiceProvider).shareZipBackup,
                          'Backup ZIP ready',
                        ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.rotateCcw, size: 18),
                title: const Text('Restore backup (ZIP)'),
                subtitle: const Text('Replaces data on this device'),
                trailing: const Icon(
                  LucideIcons.download,
                  size: 16,
                  color: AppColors.inkMuted,
                ),
                onTap: _busyBackup ? null : _confirmAndRestore,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'MacroMotion',
              style: TextStyle(fontSize: 12, color: AppColors.inkSubtle),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarPreview extends ConsumerWidget {
  const _AvatarPreview({
    required this.fileName,
    required this.name,
    required this.radius,
  });

  final String? fileName;
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'M';
    if (fileName == null || fileName!.isEmpty) {
      return Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            fontSize: radius * 0.65,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
      );
    }
    return FutureBuilder<File>(
      future: ref.read(backupServiceProvider).resolveAttachmentFile(fileName!),
      builder: (ctx, snap) {
        final file = snap.data;
        if (file == null || !file.existsSync()) {
          return Container(
            width: radius * 2,
            height: radius * 2,
            decoration: BoxDecoration(
              color: AppColors.surfaceRaised,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                fontSize: radius * 0.65,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          );
        }
        return CircleAvatar(
          radius: radius,
          backgroundImage: FileImage(file),
          backgroundColor: AppColors.surfaceRaised,
        );
      },
    );
  }
}
