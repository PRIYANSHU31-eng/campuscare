import 'dart:typed_data';

import 'package:campuscare/screens/rooms.dart';
import 'package:flutter_test/flutter_test.dart';

// Each cube face is one flat colour, so the unwrapped strip shows which face every direction came from.
void main() {
  test('the cube unwraps round the strip in the order front, right, back, left', () {
    const side = 1024;
    Uint8List flat(int r, int g, int b) {
      final p = Uint8List(side * side * 4);
      for (var i = 0; i < p.length; i += 4) {
        p[i] = r;
        p[i + 1] = g;
        p[i + 2] = b;
        p[i + 3] = 255;
      }
      return p;
    }

    final faces = [flat(255, 0, 0), flat(0, 255, 0), flat(0, 0, 255), flat(255, 255, 0), flat(255, 255, 255), flat(0, 0, 0)];
    final strip = unwrapCube(faces);
    List<int> at(double turn, double up) {
      final x = (turn * strip.width).floor() % strip.width, y = (up * (strip.height - 1)).round();
      final i = (y * strip.width + x) * 4;
      return strip.pixels.sublist(i, i + 3);
    }

    expect(at(0.0, 0.5), [255, 0, 0]); // front
    expect(at(0.25, 0.5), [0, 255, 0]); // right
    expect(at(0.5, 0.5), [0, 0, 255]); // back
    expect(at(0.75, 0.5), [255, 255, 0]); // left
    expect(at(0.0, 0.0), [255, 255, 255]); // the top edge reaches the ceiling
    expect(at(0.0, 1.0), [0, 0, 0]); // and the bottom edge the floor
    expect(strip.width / strip.height, closeTo(2 * 3.14159265 / (2 * 1.42815), 0.01));
  });
}
