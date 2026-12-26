import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme_extension.dart';

/// The card that drops from the header while the phone is listening.
///
/// It stays at the top, under the mic button, because the mic itself lives in
/// the header; nothing about voice sits at the bottom of the screen.
class VoiceListeningCard extends StatelessWidget {
  final ValueListenable<String> liveText;
  final VoidCallback onClose;

  const VoiceListeningCard({
    super.key,
    required this.liveText,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Positioned(
      top: MediaQuery.of(context).padding.top + kToolbarHeight + 6,
      left: 10,
      right: 10,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 38, offset: Offset(0, 16)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: c.expense,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: c.expense.withValues(alpha: 0.25), spreadRadius: 4),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'بسمعك…',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: onClose,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: c.scaffoldBackground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.close_rounded, size: 16, color: c.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const _Wave(),
              const SizedBox(height: 6),
              ValueListenableBuilder<String>(
                valueListenable: liveText,
                builder: (context, value, _) {
                  return Text(
                    value.isEmpty ? 'اتكلم عادي بالمصري…' : '«$value»',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: value.isEmpty ? 12 : 15,
                      fontWeight: value.isEmpty ? FontWeight.normal : FontWeight.bold,
                      color: value.isEmpty ? c.textSecondary : c.textPrimary,
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              Text(
                'لما تخلص هوريك اللي فهمته قبل أي حفظ',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: c.textSecondary),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off_rounded, size: 12, color: c.textMuted),
                  const SizedBox(width: 5),
                  Text(
                    'التعرف على الكلام محتاج نت في أغلب التليفونات',
                    style: TextStyle(fontSize: 10.5, color: c.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plain bars, animated in place. No package, no asset.
class _Wave extends StatefulWidget {
  const _Wave();

  @override
  State<_Wave> createState() => _WaveState();
}

class _WaveState extends State<_Wave> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  static const List<double> _heights = [8, 14, 20, 26, 16, 22, 12, 18, 9, 15, 21, 11, 7];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return SizedBox(
      height: 28,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(_heights.length, (i) {
              final phase = (_controller.value + i / _heights.length) % 1;
              final scale = 0.55 + 0.45 * (phase < 0.5 ? phase * 2 : (1 - phase) * 2);
              return Container(
                width: 4,
                height: _heights[i] * scale,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: c.primaryLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

/// Used for "مفهمتش", "مفيش إنترنت" and "المايك مقفول".
class VoiceProblemCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool warning;

  const VoiceProblemCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Positioned(
      top: MediaQuery.of(context).padding.top + kToolbarHeight + 6,
      left: 10,
      right: 10,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 38, offset: Offset(0, 16)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: warning ? c.warningContainer : c.scaffoldBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 26, color: warning ? c.warning : c.textSecondary),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: c.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: c.textSecondary, height: 1.7),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: onPrimary,
                  child: Text(primaryLabel,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
              ),
              if (secondaryLabel != null && onSecondary != null) ...[
                const SizedBox(height: 6),
                TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
