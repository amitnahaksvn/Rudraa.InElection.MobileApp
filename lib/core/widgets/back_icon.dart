import 'package:flutter/material.dart';

/// The app's one back arrow: the thin iOS chevron, the same size everywhere,
/// so no screen drifts to its own style. Used inside an `IconButton`, which
/// supplies the colour unless one is given.
class BackIcon extends StatelessWidget {
  /// 18 on a phone screen; pages drawn on a scaled grid pass their own.
  final double size;
  final Color? color;

  const BackIcon({super.key, this.size = 18, this.color});

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.arrow_back_ios_new_rounded, size: size, color: color);
}
