import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_text_styles.dart';

class TypewriterText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final Duration typeSpeed;
  final Duration deleteSpeed;
  final Duration fullPause;
  final Duration emptyPause;

  const TypewriterText(
    this.text, {
    super.key,
    this.style,
    this.typeSpeed = const Duration(milliseconds: 75),
    this.deleteSpeed = const Duration(milliseconds: 45),
    this.fullPause = const Duration(milliseconds: 1500),
    this.emptyPause = const Duration(milliseconds: 400),
  });

  @override
  State<TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<TypewriterText> {
  Timer? _timer;
  int _charIndex = 0;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _startAnimation();
  }

  void _startAnimation() {
    _scheduleNextStep(widget.typeSpeed);
  }

  void _scheduleNextStep(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, _step);
  }

  void _step() {
    if (!mounted) return;

    if (!_isDeleting) {
      if (_charIndex < widget.text.length) {
        setState(() {
          _charIndex++;
        });
        _scheduleNextStep(widget.typeSpeed);
      } else {
        _isDeleting = true;
        _scheduleNextStep(widget.fullPause);
      }
    } else {
      if (_charIndex > 0) {
        setState(() {
          _charIndex--;
        });
        _scheduleNextStep(widget.deleteSpeed);
      } else {
        _isDeleting = false;
        _scheduleNextStep(widget.emptyPause);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayedText = widget.text.substring(0, _charIndex);
    return Text(
      displayedText.isEmpty ? ' ' : displayedText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (widget.style ?? AppTextStyles.bodySmall).copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
