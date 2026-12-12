import 'package:flutter/material.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';

class SkeletonCard extends StatefulWidget {
  final double height;

  const SkeletonCard({super.key, this.height = 88});

  @override
  State<SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<SkeletonCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.4, end: 0.9).animate(_ctrl),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: Gs.of(context).sunken,
          borderRadius: BorderRadius.circular(Gs.radius),
        ),
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Gs.l),
        child: GsState(message, onRetry: onRetry),
      ),
    );
  }
}
