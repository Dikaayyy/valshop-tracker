import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/valorant_theme.dart';

class ResetTimer extends StatefulWidget {
  const ResetTimer({
    required this.fetchedAt,
    required this.remainingDurationInSeconds,
    this.now,
    super.key,
  });

  final DateTime fetchedAt;
  final int remainingDurationInSeconds;
  final DateTime Function()? now;

  @override
  State<ResetTimer> createState() => _ResetTimerState();
}

class _ResetTimerState extends State<ResetTimer> {
  Timer? _timer;
  late Duration _remaining;

  DateTime _currentTime() => (widget.now ?? DateTime.now)();

  DateTime get _targetTime => widget.fetchedAt.add(
        Duration(seconds: widget.remainingDurationInSeconds),
      );

  Duration _computeRemaining() {
    final diff = _targetTime.difference(_currentTime());
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant ResetTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fetchedAt != widget.fetchedAt ||
        oldWidget.remainingDurationInSeconds !=
            widget.remainingDurationInSeconds ||
        oldWidget.now != widget.now) {
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    _remaining = _computeRemaining();

    if (_remaining > Duration.zero) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        final next = _computeRemaining();
        if (next == Duration.zero) {
          _timer?.cancel();
          _timer = null;
        }
        if (mounted) {
          setState(() {
            _remaining = next;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final days = duration.inDays;
    final hours = duration.inHours.remainder(24).toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');

    if (days > 0) {
      return 'Reset dalam $days hari $hours:$minutes:$seconds';
    }
    return 'Reset dalam $hours:$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isExpired = _remaining == Duration.zero;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isExpired ? ValorantColors.redSurface : ValorantColors.voidBg,
        border: Border.all(
          color: isExpired ? ValorantColors.red : ValorantColors.redHairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            color: ValorantColors.red,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              isExpired
                  ? 'Toko sudah reset — ketuk Refresh untuk memperbarui'
                  : _formatDuration(_remaining),
              style: TextStyle(
                color: isExpired ? ValorantColors.red : ValorantColors.bone,
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
