import 'package:flutter/material.dart';

import '../../../core/theme/app_theme_extension.dart';

/// What the app can actually do by voice right now, so he never has to guess.
class VoiceCommandsScreen extends StatelessWidget {
  const VoiceCommandsScreen({super.key});

  static const List<_Group> _groups = [
    _Group('إضافة', [
      _Cmd('ضيف تاجر اسمه محمود', 'يفتح إضافة تاجر والاسم متكتوب'),
      _Cmd('ضيف وزن 250 كيلو لأحمد', 'يتأكد من الوزن والتاجر قبل الحفظ'),
      _Cmd('ضيف تحصيل 1,000 من أحمد', 'مبلغ وتاجر، وبعدها تأكيد'),
    ]),
    _Group('تنقل', [
      _Cmd('افتح التحصيل · روح للسجل', 'بين شاشات التطبيق'),
      _Cmd('افتح حساب أحمد', 'يفتح حساب التاجر بالاسم'),
    ]),
    _Group('قريب', [
      _Cmd('عدّل وزن · احذف تحصيل', 'الحذف هيكون بتأكيد أقوى', soon: true),
      _Cmd('ضيف خارج 300 بند رش', 'لسه مش في النسخة دي', soon: true),
      _Cmd('كام باقي على أحمد؟', 'أسئلة بالصوت على أرقامك', soon: true),
    ]),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Scaffold(
      backgroundColor: c.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text(
          'الأوامر اللي أقدر أعملها',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          for (final group in _groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
              child: Text(
                group.title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: c.textSecondary,
                ),
              ),
            ),
            for (final cmd in group.commands) _CmdTile(cmd: cmd),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: 4),
          Text(
            'النسخة الأولى فيها الإضافة والتنقل.\nالتعديل والحذف والأسئلة بتيجي بعدها',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.5, color: c.textMuted, height: 1.7),
          ),
        ],
      ),
    );
  }
}

class _CmdTile extends StatelessWidget {
  final _Cmd cmd;
  const _CmdTile({required this.cmd});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: cmd.soon ? c.scaffoldBackground : c.primaryContainer,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              Icons.mic_rounded,
              size: 15,
              color: cmd.soon ? c.textMuted : c.primary,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cmd.text,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: cmd.soon ? FontWeight.w600 : FontWeight.bold,
                    color: cmd.soon ? c.textSecondary : c.textPrimary,
                  ),
                ),
                if (cmd.subtitle != null)
                  Text(
                    cmd.subtitle!,
                    style: TextStyle(fontSize: 10, color: c.textMuted),
                  ),
              ],
            ),
          ),
          if (cmd.soon)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: c.warningContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'قريب',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                  color: c.warning,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Group {
  final String title;
  final List<_Cmd> commands;
  const _Group(this.title, this.commands);
}

class _Cmd {
  final String text;
  final String? subtitle;
  final bool soon;
  const _Cmd(this.text, this.subtitle, {this.soon = false});
}
