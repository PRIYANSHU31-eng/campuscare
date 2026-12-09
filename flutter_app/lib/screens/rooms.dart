import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The two rooms our guide asked us to demo, each as a 360° view you turn with a finger.
/// Same rooms and pictures as the website's "360 view" page.
class RoomTour {
  const RoomTour({required this.id, required this.name, required this.place, required this.credit, required this.load, required this.building, this.floor, this.room});
  final String id, name, place, credit;
  final Future<ui.Image> Function() load;

  /// How to find this room in the campus's building, floor and room lists when its QR code is scanned
  /// (the same rules as the website's app/rooms.ts).
  final RegExp building;
  final RegExp? floor, room;
}

/// A room QR code holds the website address with `?room=<id>`. Returns that room, or null for any other code.
RoomTour? roomFromLink(String? text) {
  final uri = Uri.tryParse(text?.trim() ?? '');
  final id = uri?.queryParameters['room'];
  for (final r in roomTours) {
    if (r.id == id) return r;
  }
  return null;
}

/// A room whose QR code was scanned (or whose link opened the app), waiting for the report form.
final pendingRoom = ValueNotifier<RoomTour?>(null);

final roomTours = [
  RoomTour(
    id: 'bsn-cr-303',
    building: RegExp('bsn', caseSensitive: false),
    floor: RegExp(r'third|\b3', caseSensitive: false),
    room: RegExp('classroom|303', caseSensitive: false),
    name: 'Classroom BSN-CR-303',
    place: 'BSN Block, third floor · Department of ISE',
    credit: 'Made from our own photos of the room, joined into one view. Faces are blurred.',
    load: () => _asset('assets/rooms/bsn-cr-303.jpg'),
  ),
  RoomTour(
    id: 'charles-babbage-lab',
    building: RegExp('babbage|csbs', caseSensitive: false),
    room: RegExp('lab', caseSensitive: false),
    name: 'Charles Babbage Lab',
    place: 'Computer lab · CSBS department',
    credit: 'The lab’s 360° photo comes from BMSIT’s official virtual tour (bmsit.ac.in).',
    load: () => _lab ??= _cubeStrip(_labBase).catchError((Object e) {
      _lab = null;
      throw e;
    }),
  ),
];

Future<ui.Image> _asset(String name) async {
  final data = await rootBundle.load(name);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}

// ---------------------------------------------------------------- the lab, from BMSIT's cube panorama

const _labBase = 'https://www.immersivetourz.com/bmsitm/media/panorama_ABA54470_B93E_8425_41C0_4C94E0ED316A_0';
const _faces = ['f', 'r', 'b', 'l', 'u', 'd'];
const _tile = 512, _grid = 2, _side = _tile * _grid;
Future<ui.Image>? _lab;

/// Downloads the six 1024 px cube faces (2 × 2 tiles each) and unwraps them into one cylinder strip.
Future<ui.Image> _cubeStrip(String base) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    Future<Uint8List> face(String f) async {
      final pixels = Uint8List(_side * _side * 4);
      await Future.wait([
        for (var row = 0; row < _grid; row++)
          for (var col = 0; col < _grid; col++)
            () async {
              final request = await client.getUrl(Uri.parse('$base/$f/3/${row}_$col.webp'));
              final response = await request.close();
              if (response.statusCode != 200) throw HttpException('Tile $f $row $col: ${response.statusCode}');
              final bytes = await consolidateHttpClientResponseBytes(response);
              final image = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
              final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
              for (var y = 0; y < image.height; y++) {
                final to = ((row * _tile + y) * _side + col * _tile) * 4;
                pixels.setRange(to, to + image.width * 4, rgba, y * image.width * 4);
              }
              image.dispose();
            }(),
      ]);
      return pixels;
    }

    final faces = await Future.wait(_faces.map(face));
    final strip = await compute(unwrapCube, faces);
    final done = await _fromPixels(strip.pixels, strip.width, strip.height);
    return done;
  } finally {
    client.close();
  }
}

Future<ui.Image> _fromPixels(Uint8List pixels, int width, int height) {
  final result = Completer<ui.Image>();
  ui.decodeImageFromPixels(pixels, width, height, ui.PixelFormat.rgba8888, result.complete);
  return result.future;
}

/// Unwraps a cube panorama (faces f r b l u d, each _side × _side RGBA, seen from inside) onto a cylinder:
/// longitude runs once round the strip and the height covers 55° above and below the horizon.
@visibleForTesting
({Uint8List pixels, int width, int height}) unwrapCube(List<Uint8List> faces) {
  const width = 2048, reach = 55.0;
  final radius = width / (2 * math.pi), top = math.tan(reach * math.pi / 180);
  final height = (2 * radius * top).round();
  final out = Uint8List(width * height * 4);
  final sines = List.generate(width, (i) => math.sin((i + 0.5) / width * 2 * math.pi));
  final cosines = List.generate(width, (i) => math.cos((i + 0.5) / width * 2 * math.pi));
  for (var j = 0; j < height; j++) {
    final y = top - (j + 0.5) / height * 2 * top; // up is positive
    for (var i = 0; i < width; i++) {
      final x = sines[i], z = cosines[i];
      final ax = x.abs(), ay = y.abs(), az = z.abs();
      int face;
      double u, v;
      if (az >= ax && az >= ay) {
        face = z > 0 ? 0 : 2;
        u = (z > 0 ? x : -x) / az;
        v = -y / az;
      } else if (ax >= ay) {
        face = x > 0 ? 1 : 3;
        u = (x > 0 ? -z : z) / ax;
        v = -y / ax;
      } else {
        face = y > 0 ? 4 : 5;
        u = x / ay;
        v = (y > 0 ? z : -z) / ay;
      }
      final px = ((u + 1) / 2 * _side).floor().clamp(0, _side - 1), py = ((v + 1) / 2 * _side).floor().clamp(0, _side - 1);
      final from = (py * _side + px) * 4, to = (j * width + i) * 4;
      final f = faces[face];
      out[to] = f[from];
      out[to + 1] = f[from + 1];
      out[to + 2] = f[from + 2];
      out[to + 3] = 255;
    }
  }
  return (pixels: out, width: width, height: height);
}

// ---------------------------------------------------------------- screen

class RoomToursScreen extends StatefulWidget {
  const RoomToursScreen({super.key});
  @override
  State<RoomToursScreen> createState() => _RoomToursScreenState();
}

class _RoomToursScreenState extends State<RoomToursScreen> {
  int _current = 0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tour = roomTours[_current];
    return Scaffold(
      appBar: AppBar(title: const Text('360 view')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Eyebrow('Demo rooms'),
            const SizedBox(height: 8),
            Text('Look around in 360°', style: text.headlineSmall),
            const SizedBox(height: 12),
            Row(children: [
              for (var i = 0; i < roomTours.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _RoomChoice(tour: roomTours[i], selected: i == _current, onTap: () => setState(() => _current = i))),
              ],
            ]),
            const SizedBox(height: 12),
            Expanded(child: _TourView(key: ValueKey(tour.name), tour: tour)),
            const SizedBox(height: 8),
            Text(tour.credit, style: text.bodySmall?.copyWith(color: Palette.muted)),
          ]),
        ),
      ),
    );
  }
}

class _RoomChoice extends StatelessWidget {
  const _RoomChoice({required this.tour, required this.selected, required this.onTap});
  final RoomTour tour;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Palette.accentSoft : Palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? Palette.accent : Palette.line, width: selected ? 1.5 : 1)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tour.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: Palette.ink)),
            const SizedBox(height: 2),
            Text(tour.place, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Palette.muted)),
          ]),
        ),
      ),
    );
  }
}

class _TourView extends StatefulWidget {
  const _TourView({super.key, required this.tour});
  final RoomTour tour;
  @override
  State<_TourView> createState() => _TourViewState();
}

class _TourViewState extends State<_TourView> {
  late Future<ui.Image> _image = widget.tour.load();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: const Color(0xFF1B1D22),
        child: FutureBuilder<ui.Image>(
          future: _image,
          builder: (context, snap) {
            if (snap.hasData) return Panorama(image: snap.data!, label: widget.tour.name);
            if (snap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.wifi_off, color: Colors.white70),
                    const SizedBox(height: 8),
                    const Text('Couldn’t load this room. Check the internet connection.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: () => setState(() => _image = widget.tour.load()), child: const Text('Try again')),
                  ]),
                ),
              );
            }
            return const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(color: Colors.white),
                SizedBox(height: 12),
                Text('Loading the 360° view…', style: TextStyle(color: Colors.white70)),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/// A cylinder panorama drawn flat and turned by dragging: the strip wraps round, so you can keep turning.
/// It turns slowly on its own until someone touches it.
class Panorama extends StatefulWidget {
  const Panorama({super.key, required this.image, required this.label});
  final ui.Image image;
  final String label;
  @override
  State<Panorama> createState() => _PanoramaState();
}

class _PanoramaState extends State<Panorama> with SingleTickerProviderStateMixin {
  double _turn = 0; // 0..1 round the room
  double _tilt = 0; // pixels up or down
  bool _touched = false;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      if (!_touched) setState(() => _turn += dt / 120);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.of(context).disableAnimations) _ticker.start();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _stop() {
    if (_touched) return;
    _touched = true;
    _ticker.stop();
  }

  void _rotate(double by) => setState(() {
        _stop();
        _turn += by;
      });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final height = box.maxHeight * 1.15, width = height * widget.image.width / widget.image.height;
      final slack = (height - box.maxHeight) / 2;
      final degrees = (((_turn % 1) + 1) % 1 * 360).round();
      return Semantics(
        label: '360° view of ${widget.label}, facing $degrees degrees. Drag to look around.',
        child: GestureDetector(
          onPanDown: (_) => setState(_stop),
          onPanUpdate: (d) => setState(() {
            _turn -= d.delta.dx / width;
            _tilt = (_tilt + d.delta.dy).clamp(-slack, slack);
          }),
          child: Stack(fit: StackFit.expand, children: [
            CustomPaint(painter: _StripPainter(widget.image, _turn, _tilt, height)),
            if (!_touched)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 56,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Color(0x8C000000), borderRadius: BorderRadius.all(Radius.circular(99))),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.swipe, size: 16, color: Colors.white),
                        SizedBox(width: 6),
                        Text('Drag to look around', style: TextStyle(color: Colors.white, fontSize: 13)),
                      ]),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _RoundButton(icon: Icons.chevron_left, label: 'Turn left', onTap: () => _rotate(-1 / 12)),
                SizedBox(width: 56, child: Text('$degrees°', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontFeatures: [FontFeature.tabularFigures()]))),
                _RoundButton(icon: Icons.chevron_right, label: 'Turn right', onTap: () => _rotate(1 / 12)),
              ]),
            ),
          ]),
        ),
      );
    });
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0x8C000000),
        shape: const CircleBorder(),
        child: IconButton(onPressed: onTap, tooltip: label, icon: Icon(icon, color: Colors.white)),
      );
}

class _StripPainter extends CustomPainter {
  _StripPainter(this.image, this.turn, this.tilt, this.height);
  final ui.Image image;
  final double turn, tilt, height;

  @override
  void paint(Canvas canvas, Size size) {
    final width = height * image.width / image.height;
    final top = (size.height - height) / 2 + tilt;
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    // The middle of the view looks at `turn` round the strip.
    var x = size.width / 2 - (((turn % 1) + 1) % 1) * width;
    while (x > 0) {
      x -= width;
    }
    for (; x < size.width; x += width) {
      canvas.drawImageRect(image, src, Rect.fromLTWH(x, top, width + 0.5, height), paint);
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.image != image || old.turn != turn || old.tilt != tilt || old.height != height;
}

/// Says which room's QR code was scanned: on the sign-in screen and at the top of the report form.
class RoomNote extends StatelessWidget {
  const RoomNote({super.key, required this.room, required this.signedIn});
  final RoomTour room;
  final bool signedIn;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Palette.accentSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border(left: BorderSide(color: Palette.accent, width: 4)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.qr_code_2, color: Palette.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(signedIn ? 'Reporting from ${room.name}' : 'You scanned the QR code for ${room.name}', style: TextStyle(fontWeight: FontWeight.w700, color: Palette.ink)),
              const SizedBox(height: 2),
              Text(
                signedIn ? '${room.place}. You scanned this room’s QR code, so its name is already in “Which item?”.' : '${room.place}. Sign in and the report form opens for this room.',
                style: TextStyle(color: Palette.ink2, height: 1.35),
              ),
            ]),
          ),
        ]),
      );
}
