import 'package:compass/src/compass_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const double gravity = 9.81;

  test('flat device facing north reads 0 degrees', () {
    final double? azimuth = computeAzimuth(0, 0, gravity, 0, 25, 0);

    expect(azimuth, isNotNull);
    expect(azimuth!, closeTo(0, 0.001));
  });

  test('flat device facing east reads 90 degrees', () {
    final double? azimuth = computeAzimuth(0, 0, gravity, -25, 0, 0);

    expect(azimuth, isNotNull);
    expect(azimuth!, closeTo(90, 0.001));
  });

  test('flat device facing south reads 180 degrees', () {
    final double? azimuth = computeAzimuth(0, 0, gravity, 0, -25, 0);

    expect(azimuth, isNotNull);
    expect(azimuth!, closeTo(180, 0.001));
  });

  test('flat device facing west reads 270 degrees', () {
    final double? azimuth = computeAzimuth(0, 0, gravity, 25, 0, 0);

    expect(azimuth, isNotNull);
    expect(azimuth!, closeTo(270, 0.001));
  });

  test('missing or parallel sensor vectors do not produce a heading', () {
    expect(computeAzimuth(0, 0, 0, 0, 25, 0), isNull);
    expect(computeAzimuth(0, 0, gravity, 0, 0, 0), isNull);
    expect(computeAzimuth(0, 0, gravity, 0, 0, 40), isNull);
  });
}
