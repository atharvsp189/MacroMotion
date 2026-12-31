import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../core/memory/memory_service.dart';
import '../../core/providers.dart';
import '../../core/units/metrics.dart';
import '../../core/widgets/common_widgets.dart';

class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({super.key});

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  final _editorCtrl = TextEditingController();
  final _chatInputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  List<CoachChatMessage> _messages = const [];
  int _tab = 0; // 0 = Chat, 1 = Notes (memory.md)
  bool _loading = true;
  bool _editing = false;
  bool _sending = false;
  bool _busySync = false;
  String? _status;
  bool _statusOk = true;

  static const _starterPrompts = [
    'Review my last workout',
    'What should I eat next to hit my macros?',
    'Analyze my last 7 days',
    'Suggest tomorrow’s session',
  ];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _editorCtrl.dispose();
    _chatInputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final memory = ref.read(memoryServiceProvider);
    final content = await memory.syncFromDatabase();
    final history = await memory.loadChatHistory();
    if (!mounted) return;
    setState(() {
      _editorCtrl.text = content;
      _messages = history;
      _loading = false;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: AppMotion.medium,
        curve: AppMotion.curve,
      );
    });
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _chatInputCtrl.text).trim();
    if (text.isEmpty || _sending) return;
    if (presetText == null) _chatInputCtrl.clear();

    final memory = ref.read(memoryServiceProvider);
    final priorHistory = List<CoachChatMessage>.from(_messages);
    final userMsg = CoachChatMessage(
      role: 'user',
      text: text,
      createdAt: toIsoLocal(DateTime.now()),
    );

    setState(() {
      _messages = [..._messages, userMsg];
      _sending = true;
      _status = null;
    });
    await memory.saveChatHistory(_messages);
    _scrollToBottom();

    try {
      if (_editing) {
        await memory.save(_editorCtrl.text);
        _editing = false;
      }
      final latestMemory = await memory.syncFromDatabase();
      if (mounted) _editorCtrl.text = latestMemory;

      final reply = await ref.read(geminiClientProvider).chatWithCoach(
            memoryMarkdown: latestMemory,
            history: priorHistory,
            userMessage: text,
          );

      final modelMsg = CoachChatMessage(
        role: 'model',
        text: reply,
        createdAt: toIsoLocal(DateTime.now()),
      );
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, modelMsg];
      });
      await memory.saveChatHistory(_messages);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = e.toString();
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _saveReplyToMemory(String replyText) async {
    final updated =
        await ref.read(memoryServiceProvider).appendSavedNote(replyText);
    if (!mounted) return;
    setState(() {
      _editorCtrl.text = updated;
      _status = 'Saved to notes';
      _statusOk = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved to notes')),
    );
  }

  Future<void> _clearChat() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear chat history?'),
        content: const Text(
          'Your profile, goals, and saved notes stay intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(memoryServiceProvider).clearChatHistory();
    if (!mounted) return;
    setState(() => _messages = const []);
  }

  Future<void> _saveEdits() async {
    await ref.read(memoryServiceProvider).save(_editorCtrl.text);
    if (!mounted) return;
    setState(() {
      _editing = false;
      _status = 'Notes saved';
      _statusOk = true;
    });
  }

  Future<void> _syncFromApp() async {
    setState(() {
      _busySync = true;
      _status = null;
    });
    try {
      await ref.read(memoryServiceProvider).save(_editorCtrl.text);
      final updated = await ref.read(memoryServiceProvider).syncFromDatabase();
      if (!mounted) return;
      setState(() {
        _editorCtrl.text = updated;
        _status = 'Synced with latest logs';
        _statusOk = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'Sync failed: $e';
          _statusOk = false;
        });
      }
    } finally {
      if (mounted) setState(() => _busySync = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Coach'),
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronLeft, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (_tab == 0 && _messages.isNotEmpty)
            IconButton(
              tooltip: 'Clear chat',
              icon: const Icon(LucideIcons.trash2, size: 18),
              onPressed: _sending ? null : _clearChat,
            ),
          IconButton(
            tooltip: 'Export notes',
            icon: const Icon(LucideIcons.share, size: 18),
            onPressed: () => ref.read(memoryServiceProvider).shareMemoryFile(),
          ),
          if (_tab == 1)
            TextButton(
              onPressed: _editing
                  ? _saveEdits
                  : () => setState(() => _editing = true),
              child: Text(_editing ? 'Save' : 'Edit'),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: QuietSegmentedControl<int>(
                    items: const [
                      (
                        value: 0,
                        label: 'Chat',
                        icon: LucideIcons.messageSquare,
                      ),
                      (
                        value: 1,
                        label: 'Notes',
                        icon: LucideIcons.notebook,
                      ),
                    ],
                    value: _tab,
                    onChanged: (v) => setState(() => _tab = v),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: _tab == 0 ? _buildChatTab() : _buildMemoryTab(),
                ),
              ],
            ),
    );
  }

  Widget _buildChatTab() {
    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
                  children: [
                    const EmptyState(
                      icon: LucideIcons.messageSquare,
                      title: 'Ask about your logs',
                      subtitle:
                          'Replies pull your goals, today’s macros, body measurements, and recent workouts',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: _starterPrompts
                          .map(
                            (p) => ActionChip(
                              label: Text(p),
                              onPressed:
                                  _sending ? null : () => _sendMessage(p),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                )
              : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  itemCount: _messages.length + (_sending ? 1 : 0),
                  itemBuilder: (ctx, i) {
                    if (_sending && i == _messages.length) {
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius:
                                BorderRadius.circular(AppRadius.card),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Checking your notes',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final msg = _messages[i];
                    return _ChatBubble(
                      message: msg,
                      onSaveToMemory: msg.isUser
                          ? null
                          : () => _saveReplyToMemory(msg.text),
                    );
                  },
                ),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _status!,
                style: TextStyle(
                  fontSize: 12,
                  color: _statusOk ? AppColors.success : AppColors.danger,
                ),
              ),
            ),
          ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatInputCtrl,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      hintText: 'Ask a question',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _sendMessage,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    foregroundColor: AppColors.surface,
                    minimumSize: const Size(44, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                  ),
                  icon: const Icon(LucideIcons.arrowUp, size: 18),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMemoryTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Edit goals, injuries, or preferences to shape replies',
                  style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _busySync ? null : _syncFromApp,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                icon: _busySync
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('Sync'),
              ),
            ],
          ),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _status!,
                style: TextStyle(
                  fontSize: 12,
                  color: _statusOk ? AppColors.success : AppColors.danger,
                ),
              ),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: _editing
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _editorCtrl,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Markdown notes',
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                  children: _renderMarkdownBlocks(_editorCtrl.text),
                ),
        ),
      ],
    );
  }

  List<Widget> _renderMarkdownBlocks(String md) {
    final widgets = <Widget>[];
    for (final raw in md.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 8));
      } else if (line.startsWith('# ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              line.substring(2).replaceAll('`', ''),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ),
        );
      } else if (line.startsWith('## ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 4),
            child: SectionLabel(line.substring(3)),
          ),
        );
      } else if (line.startsWith('### ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 2),
            child: Text(
              line.substring(4),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ),
        );
      } else if (line.startsWith('- ') || line.startsWith('  - ')) {
        final indented = line.startsWith('  - ');
        final content = line.substring(indented ? 4 : 2).replaceAll('**', '');
        widgets.add(
          Padding(
            padding: EdgeInsets.only(left: indented ? 20 : 4, top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  indented ? '◦ ' : '· ',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.inkMuted,
                  ),
                ),
                Expanded(
                  child: Text(
                    content,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        widgets.add(
          Text(
            line.replaceAll('_', '').replaceAll('**', ''),
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.inkMuted,
              height: 1.4,
            ),
          ),
        );
      }
    }
    return widgets;
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    this.onSaveToMemory,
  });

  final CoachChatMessage message;
  final VoidCallback? onSaveToMemory;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: BoxDecoration(
          color: isUser ? AppColors.ink : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppRadius.card),
            topRight: const Radius.circular(AppRadius.card),
            bottomLeft: Radius.circular(isUser ? AppRadius.card : 4),
            bottomRight: Radius.circular(isUser ? 4 : AppRadius.card),
          ),
          border: isUser ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.text.replaceAll('**', ''),
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: isUser ? AppColors.surface : AppColors.ink,
              ),
            ),
            if (!isUser && onSaveToMemory != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  onTap: onSaveToMemory,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.bookmarkPlus,
                          size: 13,
                          color: AppColors.inkMuted,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Save note',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
