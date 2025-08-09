import 'package:flutter/material.dart';
import '../models/prediction_model.dart';

class RoadSignNotification extends StatefulWidget {
  final PredictionResponse prediction;
  final VoidCallback? onDismiss;
  final Duration duration;

  const RoadSignNotification({
    Key? key,
    required this.prediction,
    this.onDismiss,
    this.duration = const Duration(seconds: 4),
  }) : super(key: key);

  @override
  State<RoadSignNotification> createState() => _RoadSignNotificationState();
}

class _RoadSignNotificationState extends State<RoadSignNotification>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutBack,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    ));

    // Start animation
    _animationController.forward();

    // Auto-dismiss after duration
    Future.delayed(widget.duration, () {
      if (mounted) {
        _dismiss();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _dismiss() async {
    await _animationController.reverse();
    if (mounted) {
      widget.onDismiss?.call();
    }
  }

  Color _getSignColor(double confidence) {
    if (confidence >= 0.9) return Colors.green;
    if (confidence >= 0.75) return Colors.blue;
    if (confidence >= 0.6) return Colors.orange;
    return Colors.red;
  }

  IconData _getSignIcon(String className) {
    final lowerClassName = className.toLowerCase();
    
    if (lowerClassName.contains('stop')) return Icons.stop;
    if (lowerClassName.contains('speed') || lowerClassName.contains('limit')) return Icons.speed;
    if (lowerClassName.contains('warning') || lowerClassName.contains('caution')) return Icons.warning;
    if (lowerClassName.contains('yield')) return Icons.merge_type;
    if (lowerClassName.contains('no') || lowerClassName.contains('prohibited')) return Icons.block;
    if (lowerClassName.contains('turn')) return Icons.turn_right;
    if (lowerClassName.contains('parking')) return Icons.local_parking;
    if (lowerClassName.contains('school')) return Icons.school;
    if (lowerClassName.contains('construction')) return Icons.construction;
    
    return Icons.traffic; // Default icon
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.prediction.success) {
      return const SizedBox.shrink();
    }

    // Get the best prediction to display
    Prediction? bestPrediction;
    
    if (widget.prediction.hasPrediction && widget.prediction.predictions.isNotEmpty) {
      // Find the highest confidence prediction
      for (final pred in widget.prediction.predictions) {
        if (bestPrediction == null || pred.confidence > bestPrediction.confidence) {
          bestPrediction = pred;
        }
      }
    } else if (widget.prediction.topPrediction != null) {
      bestPrediction = widget.prediction.topPrediction;
    }

    if (bestPrediction == null) {
      return const SizedBox.shrink();
    }

    final confidence = (bestPrediction.confidence * 100).toStringAsFixed(1);
    final signColor = _getSignColor(bestPrediction.confidence);
    final signIcon = _getSignIcon(bestPrediction.className);

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 100), // Above bottom nav
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
            border: Border.all(
              color: signColor,
              width: 2,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _dismiss,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Icon container
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: signColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        signIcon,
                        color: signColor,
                        size: 28,
                      ),
                    ),
                    
                    const SizedBox(width: 16),
                    
                    // Content
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.visibility,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'Road Sign Detected',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            bestPrediction.className,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: signColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '$confidence% confidence',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: signColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    // Dismiss button
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: _dismiss,
                      iconSize: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
} 