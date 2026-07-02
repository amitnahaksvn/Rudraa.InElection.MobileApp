import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/manifesto.dart';

/// The signature colour for each promise status, drawn from the app's status
/// palette so a "completed" promise reads the same green as a verified card.
Color kStatusColor(PromiseStatus status, AppColorScheme colors) {
  switch (status) {
    case PromiseStatus.completed:
      return colors.verified;
    case PromiseStatus.inProgress:
      return colors.info;
    case PromiseStatus.notStarted:
      return colors.inkFaint;
    case PromiseStatus.stalled:
      return colors.disputed;
    case PromiseStatus.broken:
      return colors.falseColor;
  }
}

IconData kStatusIcon(PromiseStatus status) {
  switch (status) {
    case PromiseStatus.completed:
      return Icons.check_circle;
    case PromiseStatus.inProgress:
      return Icons.trending_up;
    case PromiseStatus.notStarted:
      return Icons.radio_button_unchecked;
    case PromiseStatus.stalled:
      return Icons.pause_circle_outline;
    case PromiseStatus.broken:
      return Icons.cancel_outlined;
  }
}
