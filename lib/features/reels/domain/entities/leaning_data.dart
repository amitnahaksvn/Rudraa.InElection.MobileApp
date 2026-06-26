import 'package:equatable/equatable.dart';

class LeaningData extends Equatable {
  final int left;
  final int center;
  final int right;
  final int sources;

  const LeaningData({
    required this.left,
    required this.center,
    required this.right,
    required this.sources,
  });

  String get dominantLabel {
    final diff = right - left;
    if (diff > 26) return 'Leans right';
    if (diff > 9) return 'Centre-right';
    if (diff < -26) return 'Leans left';
    if (diff < -9) return 'Centre-left';
    return 'Evenly split';
  }

  String get dominantLean {
    final diff = right - left;
    if (diff > 9) return 'right';
    if (diff < -9) return 'left';
    return 'center';
  }

  @override
  List<Object?> get props => [left, center, right, sources];
}

class OutletDot extends Equatable {
  final String name;
  final int lean;

  const OutletDot({required this.name, required this.lean});

  String get leanLabel => lean > 9 ? 'right' : (lean < -9 ? 'left' : 'center');

  @override
  List<Object?> get props => [name, lean];
}
