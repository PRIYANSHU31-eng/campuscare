import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';
import 'rooms.dart';

/// Scans the QR code at a room's door and returns that room, so the report form opens for it.
class ScanRoomScreen extends StatefulWidget {
  const ScanRoomScreen({super.key});
  @override
  State<ScanRoomScreen> createState() => _ScanRoomScreenState();
}

class _ScanRoomScreenState extends State<ScanRoomScreen> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
  bool _done = false;
  String _message = 'Point the camera at the CampusCare QR code on the classroom or lab door.';

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _found(BarcodeCapture capture) {
    if (_done) return;
    for (final code in capture.barcodes) {
      final room = roomFromLink(code.rawValue);
      if (room != null) {
        _done = true;
        Navigator.pop(context, room);
        return;
      }
    }
    setState(() => _message = 'That isn’t a CampusCare room code. Look for the CampusCare poster at the door.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: const Text('Scan the room’s QR code'),
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          actions: [IconButton(onPressed: _camera.toggleTorch, tooltip: 'Torch', icon: const Icon(Icons.flashlight_on_outlined))],
        ),
        body: Stack(fit: StackFit.expand, children: [
          MobileScanner(
            controller: _camera,
            onDetect: _found,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('The camera couldn’t start. Allow CampusCare to use the camera in your phone’s settings, then try again.',
                    textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(border: Border.all(color: Palette.logoAmber, width: 4), borderRadius: BorderRadius.circular(24)),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 32,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(14)),
              child: Text(_message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, height: 1.35)),
            ),
          ),
        ]),
      );
}
