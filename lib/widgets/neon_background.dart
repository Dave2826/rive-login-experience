import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// Fondo global de la app: degradado nocturno de Miami con destellos neón.
///
/// Se usa como fondo de cada pantalla para mantener una identidad coherente
/// sin duplicar decoraciones.
class NeonBackground extends StatelessWidget {
  const NeonBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.backdrop),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const Positioned(
            top: -90,
            right: -70,
            child: _Glow(color: AppColors.neonPink, size: 240),
          ),
          const Positioned(
            top: 240,
            left: -100,
            child: _Glow(color: AppColors.neonCyan, size: 250),
          ),
          const Positioned(
            bottom: -120,
            right: -50,
            child: _Glow(color: AppColors.coral, size: 220),
          ),
          child,
        ],
      ),
    );
  }
}

/// Halo circular difuminado que aporta profundidad al fondo.
class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[
              color.withValues(alpha: 0.30),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}
