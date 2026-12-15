import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luminor/ui/camera.dart';

void main() {
  const view = Rect.fromLTWH(300, 10, 600, 380);
  final room = Camera.roomIn(view.size);
  final ground = Offset.zero & room;
  final camera = Camera.over(ground, view);

  test('the largest stretch of table that fits a view just fills it', () {
    final farLeft = camera.project(ground.topLeft);
    final farRight = camera.project(ground.topRight);
    final nearLeft = camera.project(ground.bottomLeft);
    final nearRight = camera.project(ground.bottomRight);

    // The near edge runs from side to side of the view, along its bottom.
    expect(nearLeft.dx, closeTo(view.left, 0.001));
    expect(nearRight.dx, closeTo(view.right, 0.001));
    expect(nearLeft.dy, closeTo(view.bottom, 0.001));
    expect(nearRight.dy, closeTo(view.bottom, 0.001));
    // The far edge lies along the top, and is shorter.
    expect(farLeft.dy, closeTo(view.top, 0.001));
    expect(farRight.dy, closeTo(view.top, 0.001));
    expect(farLeft.dx, greaterThan(view.left));
    expect(farRight.dx, lessThan(view.right));
    expect(
      (farRight.dx - farLeft.dx) / (nearRight.dx - nearLeft.dx),
      closeTo(Camera.farScale, 0.001),
    );
    // The table is narrower than the view and deeper.
    expect(room.width, lessThan(view.width));
    expect(room.height, greaterThan(view.height));
  });

  test('a smaller stretch of table is shown in the middle of the view', () {
    final small = Rect.fromLTWH(0, 0, room.width, room.height / 2);
    final close = Camera.over(small, view);
    final top = close.project(small.topCenter).dy;
    final bottom = close.project(small.bottomCenter).dy;
    expect(top, greaterThan(view.top));
    expect(bottom, lessThan(view.bottom));
    expect((top + bottom) / 2, closeTo(view.center.dy, 0.001));
    expect(close.project(small.center).dx, closeTo(view.center.dx, 0.001));
  });

  test('things further off are drawn smaller', () {
    final far = camera.scaleAt(ground.topCenter);
    final middle = camera.scaleAt(ground.center);
    final near = camera.scaleAt(ground.bottomCenter);
    expect(middle, closeTo(1, 0.001));
    expect(far, lessThan(middle));
    expect(near, greaterThan(middle));
    expect(far / near, closeTo(Camera.farScale, 0.001));
    // Depth is foreshortened: a step towards the viewer covers less of the
    // screen than the same step sideways.
    final here = camera.project(ground.center);
    final aside = camera.project(ground.center + const Offset(10, 0));
    final nearer = camera.project(ground.center + const Offset(0, 10));
    expect(aside.dx - here.dx, closeTo(10, 0.01));
    expect(nearer.dy - here.dy, lessThan(10));
    expect(nearer.dy - here.dy, greaterThan(8));
  });

  test('what stands up from the table shows above where it stands, and '
      'leans outward', () {
    final middle = ground.center;
    expect(camera.project(middle, 20).dy, lessThan(camera.project(middle).dy));
    expect(
      camera.project(middle, 20).dx,
      closeTo(camera.project(middle).dx, 0.001),
    );
    final right = ground.centerRight;
    expect(camera.project(right, 20).dx, greaterThan(camera.project(right).dx));
    final left = ground.centerLeft;
    expect(camera.project(left, 20).dx, lessThan(camera.project(left).dx));
    // Nearer the eye is larger.
    expect(camera.scaleAt(middle, 20), greaterThan(camera.scaleAt(middle)));
  });

  test('every point of the screen is some point of the table', () {
    final random = Random(1);
    for (var i = 0; i < 200; i++) {
      final at = Offset(
        ground.left - 200 + random.nextDouble() * (ground.width + 400),
        ground.top - 100 + random.nextDouble() * (ground.height + 200),
      );
      final back = camera.unproject(camera.project(at));
      expect(back.dx, closeTo(at.dx, 0.0001));
      expect(back.dy, closeTo(at.dy, 0.0001));
    }
  });

  test('the matrix puts things where the camera says they are seen', () {
    final random = Random(2);
    for (var i = 0; i < 100; i++) {
      final at = Offset(
        random.nextDouble() * ground.width,
        random.nextDouble() * ground.height,
      );
      final height = random.nextDouble() * 40;
      final raised = camera.matrix.multiplied(
        Matrix4.translationValues(0, 0, height),
      );
      final seen = MatrixUtils.transformPoint(raised, at);
      final expected = camera.project(at, height);
      expect(seen.dx, closeTo(expected.dx, 0.0001));
      expect(seen.dy, closeTo(expected.dy, 0.0001));
    }
  });
}
