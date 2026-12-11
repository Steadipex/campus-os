import 'dart:math' as math;

/// Classes needed to reach [targetPercent], assuming all future classes attended.
int classesNeeded({
  required int attended,
  required int held,
  required double targetPercent,
}) {
  if (held <= 0 ||
      attended < 0 ||
      attended > held ||
      targetPercent <= 0 ||
      targetPercent >= 100) {
    throw ArgumentError('Invalid attendance values');
  }
  final target = targetPercent / 100;
  return math.max(0, ((target * held - attended) / (1 - target)).ceil());
}
