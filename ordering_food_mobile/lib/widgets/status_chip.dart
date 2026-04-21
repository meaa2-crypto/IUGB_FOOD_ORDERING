import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.status,
    this.showIcon = true,
    this.compact = false,
  });

  final String status;
  final bool showIcon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bg = AppTokens.statusColor(status);
    final fg = AppTokens.statusForeground(status);
    final icon = AppTokens.statusIcon(status);
    final label = AppTokens.statusLabel(status);

    return Semantics(
      label: 'Status: $label',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 3 : 6,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTokens.radiusFull),
          border: Border.all(color: fg.withValues(alpha: 51)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showIcon) ...[
              Icon(icon, size: compact ? 12 : 15, color: fg),
              SizedBox(width: compact ? 4 : 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 11 : 13,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.currentStatus});

  final String currentStatus;

  static const _steps = [
    'pending',
    'confirmed',
    'preparing',
    'ready',
    'picked_up',
    'delivered',
  ];

  @override
  Widget build(BuildContext context) {
    final normalized = currentStatus.toLowerCase();
    final cancelled = normalized == 'cancelled';
    if (cancelled) {
      return StatusChip(status: 'cancelled');
    }

    final currentIdx = _steps.indexOf(normalized);

    return Row(
      children: List.generate(_steps.length * 2 - 1, (i) {
        if (i.isOdd) {
          final stepIdx = i ~/ 2;
          final passed = stepIdx < currentIdx;
          return Expanded(
            child: Container(
              height: 2,
              color: passed ? AppTokens.primary : AppTokens.grey200,
            ),
          );
        }

        final stepIdx = i ~/ 2;
        final step = _steps[stepIdx];
        final isDone = stepIdx < currentIdx;
        final isCurrent = stepIdx == currentIdx;

        Color bg;
        Color fg;
        IconData icon;

        if (isDone) {
          bg = AppTokens.primary;
          fg = Colors.white;
          icon = Icons.check_rounded;
        } else if (isCurrent) {
          bg = AppTokens.statusColor(step);
          fg = AppTokens.statusForeground(step);
          icon = AppTokens.statusIcon(step);
        } else {
          bg = AppTokens.grey100;
          fg = AppTokens.grey400;
          icon = AppTokens.statusIcon(step);
        }

        return Semantics(
          label: AppTokens.statusLabel(step),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: isCurrent
                  ? Border.all(
                      color: AppTokens.statusForeground(
                        step,
                      ).withValues(alpha: 77),
                      width: 2,
                    )
                  : null,
            ),
            child: Icon(icon, size: 16, color: fg),
          ),
        );
      }),
    );
  }
}
