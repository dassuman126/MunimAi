import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/ai_chat_provider.dart';
import '../../providers/settings_provider.dart';

class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key});

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final SpeechToText _speech = SpeechToText();
  bool _speechAvailable = false;
  bool _isListening = false;
  String _voiceLocaleId = 'en_IN';

  static const _quickPrompts = [
    'Safe to spend today?',
    'Monthly close',
    'Find leaks',
    'Add 450 lunch at Swiggy via UPI',
    'Add 75000 salary income to bank',
    'Add Netflix subscription 649 monthly on credit card',
    'Fetch my last 5 UPI transactions',
  ];

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    try {
      _speechAvailable = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
    } catch (_) {
      _speechAvailable = false;
    }
  }

  Future<void> _toggleVoice() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      if (_ctrl.text.trim().isNotEmpty) {
        await _send();
      }
      return;
    }

    if (Platform.isAndroid) {
      const channel = MethodChannel('com.munimai.app/sms');
      final micGranted = await channel.invokeMethod<bool>('requestMicPermission') ?? false;
      if (!micGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Microphone permission is required for voice commands.')),
          );
        }
        return;
      }
    }

    if (!_speechAvailable) {
      await _initSpeech();
    }
    if (!_speechAvailable) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Speech recognition is unavailable on this device.')),
        );
      }
      return;
    }

    setState(() => _isListening = true);
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: _voiceLocaleId,
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
      ),
      onResult: (res) {
        if (!mounted) return;
        setState(() {
          _ctrl.text = res.recognizedWords;
          _ctrl.selection = TextSelection.fromPosition(
            TextPosition(offset: _ctrl.text.length),
          );
        });
        if (res.finalResult && res.recognizedWords.trim().isNotEmpty) {
          setState(() => _isListening = false);
          _send();
        }
      },
    );
  }

  @override
  void dispose() {
    _speech.stop();
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = preset ?? _ctrl.text;
    if (text.trim().isEmpty) return;
    if (preset == null) _ctrl.clear();
    await ref.read(aiChatProvider.notifier).send(text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(aiChatProvider);
    final settings = ref.watch(settingsProvider);
    final strings = ref.watch(stringsProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: AppColors.aiGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.navAi, style: const TextStyle(fontSize: 17)),
                Text(
                  settings.tier == SubscriptionTier.free
                      ? 'Free • ${settings.remainingFreeMessages}/${settings.freeDailyLimit} left today'
                      : 'Pro • ${settings.aiProvider.name.toUpperCase()} • Unlimited',
                  style: TextStyle(fontSize: 11, color: fColors.muted),
                ),
              ],
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Voice Language',
            icon: const Icon(Icons.translate_rounded),
            initialValue: _voiceLocaleId,
            onSelected: (v) => setState(() => _voiceLocaleId = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'en_IN', child: Text('English (India)')),
              PopupMenuItem(value: 'hi_IN', child: Text('हिन्दी (Hindi)')),
              PopupMenuItem(value: 'bn_IN', child: Text('বাংলা (Bengali)')),
            ],
          ),
          IconButton(
            tooltip: 'AI Provider Settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push('/settings'),
          ),
          IconButton(
            tooltip: 'Clear Chat',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () => ref.read(aiChatProvider.notifier).clearChat(),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _quickPrompts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => ActionChip(
                label: Text(_quickPrompts[i], style: const TextStyle(fontSize: 12)),
                onPressed: () => _send(_quickPrompts[i]),
              ),
            ),
          ),
          if (_isListening)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.graphic_eq, color: AppColors.primary, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Listening... Speak expense, income, subscription, or "fetch transactions".',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 16),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              itemCount: chat.messages.length + (chat.isSending ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= chat.messages.length) {
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ),
                  );
                }
                final msg = chat.messages[i];
                return Align(
                  alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.82,
                    ),
                    decoration: BoxDecoration(
                      color: msg.isUser
                          ? AppColors.primary
                          : Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(18),
                      border: msg.isUser
                          ? null
                          : Border.all(
                              color: Theme.of(context).dividerTheme.color ?? Colors.black12,
                            ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!msg.isUser)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              msg.providerLabel,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        SelectableText(
                          msg.content,
                          style: TextStyle(
                            color: msg.isUser ? Colors.white : null,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: _isListening ? 'Stop Listening' : 'Voice Command',
                    onPressed: chat.isSending ? null : _toggleVoice,
                    style: IconButton.styleFrom(
                      backgroundColor: _isListening
                          ? AppColors.expense.withValues(alpha: 0.16)
                          : AppColors.secondary.withValues(alpha: 0.14),
                    ),
                    icon: Icon(
                      _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      color: _isListening ? AppColors.expense : AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: _isListening
                            ? 'Listening...'
                            : 'Speak or type: add expense/income/sub or fetch...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FloatingActionButton.small(
                    heroTag: 'send_ai',
                    onPressed: chat.isSending ? null : () => _send(),
                    child: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
