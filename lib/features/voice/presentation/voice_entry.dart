import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../assistant/data/assistant_key_store.dart';
import '../../assistant/presentation/assistant_screen.dart';
import '../domain/voice_intent.dart';
import '../domain/voice_parser.dart';
import '../domain/voice_recognizer.dart';
import 'voice_button.dart';
import 'voice_commands_screen.dart';
import 'voice_confirm_sheet.dart';
import 'voice_listening_card.dart';

/// The header mic plus everything that happens after the tap.
///
/// Flow: tap → card drops from the header → the phone's recogniser writes the
/// text as he speaks → the parser reads it → a confirmation sheet for anything
/// that writes → [onIntent] opens the app's own form, prefilled.
class VoiceEntry extends StatefulWidget {
  /// Read fresh on every command so a trader added a minute ago is known.
  final List<VoiceTrader> Function() traders;

  /// What to do with a finished, confirmed intent.
  final Future<void> Function(VoiceIntent intent) onIntent;

  /// The record the current screen already shows (the trader whose account is
  /// open). Filled, the sentence does not have to name it.
  final VoiceTrader? contextTrader;

  const VoiceEntry({
    super.key,
    required this.traders,
    required this.onIntent,
    this.contextTrader,
  });

  @override
  State<VoiceEntry> createState() => _VoiceEntryState();
}

class _VoiceEntryState extends State<VoiceEntry> {
  final VoiceRecognizer _recognizer = VoiceRecognizer();
  final ValueNotifier<String> _liveText = ValueNotifier<String>('');
  OverlayEntry? _overlay;
  bool _listening = false;
  bool _handling = false;

  @override
  void dispose() {
    _removeOverlay();
    _liveText.dispose();
    super.dispose();
  }

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  void _putOverlay(Widget child) {
    _removeOverlay();
    final overlay = Overlay.of(context);
    _overlay = OverlayEntry(
      builder: (_) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: _cancel,
              child: const ColoredBox(color: Color(0x570E1712)),
            ),
          ),
          child,
        ],
      ),
    );
    overlay.insert(_overlay!);
  }

  Future<void> _onTap() async {
    // With a Gemini key saved, the mic opens the spoken conversation; without
    // one the app keeps the offline commands it already has.
    if (!_listening && !_handling) {
      final key = await AssistantKeyStore.read();
      if (!mounted) return;
      if (key != null) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AssistantScreen(),
          ),
        );
        return;
      }
    }
    if (_listening) {
      await _recognizer.stop();
      return;
    }
    if (_handling) return;
    _handling = true;
    _liveText.value = '';
    _listening = true;
    if (mounted) setState(() {});

    _putOverlay(VoiceListeningCard(liveText: _liveText, onClose: _cancel));

    await _recognizer.start(
      onText: (text, isFinal) {
        _liveText.value = text;
      },
      onDone: (error) {
        if (!mounted) return;
        _listening = false;
        setState(() {});
        _removeOverlay();
        _handling = false;
        if (error != null) {
          _showError(error);
        } else {
          _finish(_liveText.value);
        }
      },
    );
  }

  Future<void> _cancel() async {
    await _recognizer.cancel();
    if (!mounted) return;
    _removeOverlay();
    _listening = false;
    _handling = false;
    setState(() {});
  }

  void _showError(VoiceListenError error) {
    switch (error) {
      case VoiceListenError.network:
        _putOverlay(VoiceProblemCard(
          icon: Icons.wifi_off_rounded,
          warning: true,
          title: 'مفيش إنترنت',
          body: 'التعرف على الكلام في تليفونك محتاج نت في أغلب التليفونات.\n'
              'وصّل النت وجرب تاني — ومش هسجل أي حاجة من غير تأكيدك.',
          primaryLabel: 'جرب تاني',
          onPrimary: () {
            _removeOverlay();
            _onTap();
          },
          secondaryLabel: 'أقفل',
          onSecondary: _removeOverlay,
        ));
      case VoiceListenError.permission:
        _putOverlay(VoiceProblemCard(
          icon: Icons.mic_off_rounded,
          warning: true,
          title: 'المايك مقفول',
          body: 'مزرعتي محتاج إذن المايك عشان يسمعك.\n'
              'من إعدادات التليفون: التطبيقات ← مزرعتي ← الأذونات ← المايك.',
          primaryLabel: 'تمام',
          onPrimary: _removeOverlay,
        ));
      case VoiceListenError.noMatch:
        _putOverlay(VoiceProblemCard(
          icon: Icons.help_outline_rounded,
          title: 'مفهمتش الأمر ده',
          body: 'جرّب تقول كده:\nضيف وزن ٢٥٠ كيلو لأحمد · ضيف تاجر اسمه محمود · افتح التحصيل',
          primaryLabel: 'اتكلم تاني',
          onPrimary: () {
            _removeOverlay();
            _onTap();
          },
          secondaryLabel: 'شوف كل الأوامر',
          onSecondary: () {
            _removeOverlay();
            _openCommands();
          },
        ));
      case VoiceListenError.unavailable:
      case VoiceListenError.busy:
      case VoiceListenError.unknown:
        _putOverlay(VoiceProblemCard(
          icon: Icons.mic_off_rounded,
          warning: true,
          title: 'مش قادر أسمع',
          body: 'التليفون مش لاقي محرك كلام عربي. جرّب تاني، أو اكتب بدل ما تتكلم.',
          primaryLabel: 'جرب تاني',
          onPrimary: () {
            _removeOverlay();
            _onTap();
          },
        ));
    }
  }

  Future<void> _finish(String text) async {
    final parsed = VoiceParser.parse(text, traders: widget.traders());
    final contextTrader = widget.contextTrader;
    final intent = contextTrader == null
        ? parsed
        : parsed.bindToTrader(contextTrader);

    if (intent.type == VoiceIntentType.addOutgoing) {
      // Parsed, deliberately not wired yet: stage 1 covers trader, weight,
      // collection and navigation.
      _putOverlay(VoiceProblemCard(
        icon: Icons.help_outline_rounded,
        title: '«خارج» لسه مش في النسخة دي',
        body: 'الإضافة بالصوت شغالة للتاجر والوزن والتحصيل. الخارج هييجي بعدهم.',
        primaryLabel: 'تمام',
        onPrimary: _removeOverlay,
      ));
      return;
    }

    if (intent.type == VoiceIntentType.unknown ||
        intent.type == VoiceIntentType.unsupported ||
        (intent.problem != null && !intent.isComplete)) {
      _putOverlay(VoiceProblemCard(
        icon: Icons.help_outline_rounded,
        title: intent.problem ?? 'مفهمتش الأمر ده',
        body: 'سمعت: «$text»\nجرّب تقول كده:\n'
            'ضيف وزن ٢٥٠ كيلو لأحمد · ضيف تاجر اسمه محمود · افتح التحصيل',
        primaryLabel: 'اتكلم تاني',
        onPrimary: () {
          _removeOverlay();
          _onTap();
        },
        secondaryLabel: 'شوف كل الأوامر',
        onSecondary: () {
          _removeOverlay();
          _openCommands();
        },
      ));
      return;
    }

    if (!intent.isComplete) {
      _putOverlay(VoiceProblemCard(
        icon: Icons.help_outline_rounded,
        title: 'ناقص ${intent.missing.join(' و')}',
        body: 'سمعت: «$text»\nقول الأمر كامل، مثلاً: ضيف وزن ٢٥٠ كيلو لأحمد',
        primaryLabel: 'اتكلم تاني',
        onPrimary: () {
          _removeOverlay();
          _onTap();
        },
      ));
      return;
    }

    if (intent.type == VoiceIntentType.openTrader ||
        intent.type == VoiceIntentType.navigate) {
      await widget.onIntent(intent);
      return;
    }

    final ok = await VoiceConfirmSheet.show(context, intent);
    if (ok == true) {
      await widget.onIntent(intent);
    }
  }

  void _openCommands() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const VoiceCommandsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return VoiceButton(listening: _listening, onTap: _onTap);
  }
}
