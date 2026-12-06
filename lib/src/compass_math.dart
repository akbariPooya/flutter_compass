import 'dart:math';

import 'package:vector_math/vector_math.dart';

/// Tilt-compensated azimuth from accelerometer and magnetometer samples.
///
/// The result is in degrees:
/// 0   -> North
/// 90  -> East
/// 180 -> South
/// 270 -> West
///
/// Returns null when either vector is missing or the two are parallel, so a
/// stable east/north basis cannot be built.
double? computeAzimuth(
  double accelerometerX,
  double accelerometerY,
  double accelerometerZ,
  double magnetometerX,
  double magnetometerY,
  double magnetometerZ,
) {
  final Vector3 gravity = Vector3(
    accelerometerX,
    accelerometerY,
    accelerometerZ,
  );

  final Vector3 magnetic = Vector3(
    magnetometerX,
    magnetometerY,
    magnetometerZ,
  );

  if (gravity.length == 0 || magnetic.length == 0) {
    return null;
  }

  gravity.normalize();
  magnetic.normalize();

  /// East vector = magnetic x gravity
  final Vector3 east = magnetic.cross(gravity);

  if (east.length == 0) {
    return null;
  }

  east.normalize();

  /// North vector = gravity x east
  final Vector3 north = gravity.cross(east);

  if (north.length == 0) {
    return null;
  }

  north.normalize();

  /// Equivalent to Android SensorManager.getOrientation()[0]
  final double azimuthRadians = atan2(east.y, north.y);

  double azimuthDegrees = degrees(azimuthRadians);

  if (azimuthDegrees < 0) {
    azimuthDegrees += 360;
  }

  return azimuthDegrees;
}
