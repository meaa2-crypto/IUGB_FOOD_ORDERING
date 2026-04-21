import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/review_service.dart';
import '../theme/app_tokens.dart';

class RateOrderScreen extends StatefulWidget {
  const RateOrderScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<RateOrderScreen> createState() => _RateOrderScreenState();
}

class _RateOrderScreenState extends State<RateOrderScreen>
    with SingleTickerProviderStateMixin {
  int _rating = 0;
  int _hoveredStar = 0;
  final Set<String> _tags = {};
  final _commentCtrl = TextEditingController();
  bool _isSubmitting = false;
  bool _submitted = false;

  late final AnimationController _successCtrl;
  late final Animation<double> _successAnim;

  static const _quickTags = [
    '😋 Delicious',
    '⚡ Fast delivery',
    '👍 Generous portions',
    '🌡️ Hot on arrival',
    '📦 Well packaged',
    '😊 Friendly service',
  ];

  @override
  void initState() {
    super.initState();
    _successCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _successAnim = CurvedAnimation(
      parent: _successCtrl,
      curve: Curves.elasticOut,
    );
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _successCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a rating between 1 and 5 stars'),
          backgroundColor: AppTokens.warning,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    HapticFeedback.mediumImpact();

    try {
      final svc = context.read<ReviewService>();
      await svc.createReview(
        orderId: widget.orderId,
        rating: _rating,
        comment: _commentCtrl.text,
      );

      if (!mounted) return;

      setState(() {
        _submitted = true;
      });
      await _successCtrl.forward();
      HapticFeedback.heavyImpact();

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: unable to submit your review')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rate Order'),
        leading: IconButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ),
      body: _submitted
          ? _SuccessView(animation: _successAnim, rating: _rating)
          : ListView(
              padding: const EdgeInsets.all(AppTokens.lg),
              children: [
                Text(
                  'How was your order?',
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppTokens.xs),
                Text(
                  'Order #${widget.orderId}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTokens.grey600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppTokens.xl),

                _StarRating(
                  rating: _rating,
                  hovered: _hoveredStar,
                  onHover: (i) => setState(() => _hoveredStar = i),
                  onRate: (i) {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _rating = i;
                      _hoveredStar = 0;
                    });
                  },
                  disabled: _isSubmitting,
                ),

                const SizedBox(height: AppTokens.sm),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    _ratingLabel(_rating),
                    key: ValueKey(_rating),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: _rating > 0
                          ? _ratingColor(_rating)
                          : AppTokens.grey400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),

                const SizedBox(height: AppTokens.xl),
                Text(
                  'What did you enjoy?',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppTokens.sm),
                Wrap(
                  spacing: AppTokens.sm,
                  runSpacing: AppTokens.sm,
                  children: _quickTags.map((tag) {
                    final selected = _tags.contains(tag);
                    return FilterChip(
                      label: Text(tag),
                      selected: selected,
                      onSelected: _isSubmitting
                          ? null
                          : (_) {
                              HapticFeedback.selectionClick();
                              setState(() {
                                if (selected) {
                                  _tags.remove(tag);
                                } else {
                                  _tags.add(tag);
                                }
                              });
                            },
                      selectedColor: AppTokens.primary.withValues(alpha: 38),
                      checkmarkColor: AppTokens.primary,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        color: selected ? AppTokens.primary : AppTokens.grey600,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                      side: BorderSide(
                        color: selected ? AppTokens.primary : AppTokens.grey200,
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: AppTokens.xl),
                Text(
                  'Comment (optional)',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppTokens.sm),
                TextField(
                  controller: _commentCtrl,
                  maxLines: 4,
                  maxLength: 500,
                  enabled: !_isSubmitting,
                  decoration: InputDecoration(
                    hintText: 'Share your experience...',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    ),
                  ),
                ),

                const SizedBox(height: AppTokens.xl),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation(Colors.white),
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                    label: Text(_isSubmitting ? 'Submitting...' : 'Submit'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _rating == 0
                          ? AppTokens.grey200
                          : _ratingColor(_rating),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _StarRating extends StatelessWidget {
  const _StarRating({
    required this.rating,
    required this.hovered,
    required this.onHover,
    required this.onRate,
    required this.disabled,
  });

  final int rating;
  final int hovered;
  final ValueChanged<int> onHover;
  final ValueChanged<int> onRate;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final effective = hovered > 0 ? hovered : rating;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (i) {
        final v = i + 1;
        final selected = v <= effective;
        return MouseRegion(
          onEnter: (_) => onHover(v),
          onExit: (_) => onHover(0),
          child: IconButton(
            onPressed: disabled ? null : () => onRate(v),
            icon: AnimatedScale(
              scale: selected ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 120),
              child: Icon(
                selected ? Icons.star_rounded : Icons.star_border_rounded,
                color: selected ? Colors.amber : AppTokens.grey400,
                size: 34,
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.animation, required this.rating});

  final Animation<double> animation;
  final int rating;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ScaleTransition(
        scale: animation,
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: AppTokens.success,
                size: 72,
              ),
              const SizedBox(height: AppTokens.sm),
              Text('Thank you!', style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppTokens.xs),
              Text(
                'Your rating: $rating/5',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTokens.grey600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _ratingLabel(int r) {
  switch (r) {
    case 1:
      return 'Disappointing';
    case 2:
      return 'Mediocre';
    case 3:
      return 'Okay';
    case 4:
      return 'Very good';
    case 5:
      return 'Excellent';
    default:
      return 'Select a rating';
  }
}

Color _ratingColor(int r) {
  if (r >= 5) return AppTokens.success;
  if (r >= 4) return AppTokens.accent;
  if (r >= 3) return AppTokens.warning;
  return AppTokens.error;
}
