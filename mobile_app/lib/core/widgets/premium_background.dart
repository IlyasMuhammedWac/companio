import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

class StandardPremiumBackground extends StatefulWidget {
  const StandardPremiumBackground({super.key});

  @override
  State<StandardPremiumBackground> createState() =>
      _StandardPremiumBackgroundState();
}

class _StandardPremiumBackgroundState extends State<StandardPremiumBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Get colors based on time of day (Environmental Awareness)
  List<Color> _getThemeColors() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 8) {
      // Dawn (Soft Oranges/Pinks)
      return [
        const Color(0xFFFF9A9E),
        const Color(0xFFFAD0C4),
        const Color(0xFFFED0BB),
      ];
    } else if (hour >= 8 && hour < 17) {
      // Day (Vibrant Blues)
      return [
        const Color(0xFF3B82F6),
        const Color(0xFF06B6D4),
        const Color(0xFF1E40AF),
      ];
    } else if (hour >= 17 && hour < 20) {
      // Dusk (Deep Purples/Violets)
      return [
        const Color(0xFF7C3AED),
        const Color(0xFF4C1D95),
        const Color(0xFFF472B6),
      ];
    } else {
      // Night (Deep Navy/Black)
      return [
        const Color(0xFF0F172A),
        const Color(0xFF1E1B4B),
        const Color(0xFF312E81),
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = _getThemeColors();
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          children: [
            Container(color: const Color(0xFF0F172A)),
            _AnimatedMeshBlob(
              color: colors[0].withValues(alpha: 0.3),
              offset: Offset(
                math.sin(_controller.value * 2 * math.pi) * 120,
                math.cos(_controller.value * 2 * math.pi) * 220,
              ),
              size: 550,
            ),
            _AnimatedMeshBlob(
              color: colors[1].withValues(alpha: 0.2),
              offset: Offset(
                math.cos(_controller.value * 2 * math.pi) * 250,
                math.sin(_controller.value * 2 * math.pi) * 180,
              ),
              size: 450,
            ),
            _AnimatedMeshBlob(
              color: colors[2].withValues(alpha: 0.15),
              offset: Offset(
                math.sin(_controller.value * 2 * math.pi + 1.2) * 180,
                math.cos(_controller.value * 2 * math.pi + 0.6) * 120,
              ),
              size: 500,
            ),
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 90, sigmaY: 90),
                child: Container(color: Colors.transparent),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AnimatedMeshBlob extends StatelessWidget {
  final Color color;
  final Offset offset;
  final double size;

  const _AnimatedMeshBlob({
    required this.color,
    required this.offset,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Transform.translate(
        offset: offset,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
      ),
    );
  }
}
