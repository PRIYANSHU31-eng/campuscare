import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// CampusCare colours: blue for wayfinding and red for the one action that matters.
class Palette {
  static const paper = Color(0xFFF4F7FB);
  static const card = Color(0xFFFFFFFF);
  static const sunk = Color(0xFFEDF1F7);
  static const ink = Color(0xFF231F20);
  static const ink2 = Color(0xFF3D4350);
  static const muted = Color(0xFF5D6574);
  static const line = Color(0xFFE2E8F0);
  static const accent = Color(0xFF2F67A8);
  static const accentSoft = Color(0xFFE8F0FA);
  static const bmsBlue = Color(0xFF3A74B8);
  static const bmsBlueDeep = Color(0xFF1F4F8C);
  static const cta = Color(0xFFD12F2F);
  static const ctaSoft = Color(0xFFFDECEC);
  static const blue = Color(0xFF2F67A8);
  static const blueSoft = Color(0xFFE8F0FA);
  static const green = Color(0xFF1E7A4C);
  static const greenSoft = Color(0xFFE4F4EA);
  static const red = Color(0xFFC62828);
  static const redSoft = Color(0xFFFDEAEA);
  static const amber = Color(0xFF7A4F06);
  static const amberSoft = Color(0xFFFDF5E2);
}

ThemeData campusTheme() {
  // Rohit's faces, the same as the website: Host Grotesk to read, Atkinson Hyperlegible Mono for ids and times.
  final body = GoogleFonts.hostGroteskTextTheme();
  TextStyle display(double size, [FontWeight w = FontWeight.w600]) =>
      GoogleFonts.hostGrotesk(fontSize: size, fontWeight: w, color: Palette.ink, height: 1.12, letterSpacing: size * -0.03);
  final text = body.copyWith(
    headlineLarge: display(31, FontWeight.w500),
    headlineMedium: display(25, FontWeight.w500),
    headlineSmall: display(22),
    titleLarge: display(20),
    titleMedium: body.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: Palette.ink),
    bodyLarge: body.bodyLarge?.copyWith(color: Palette.ink, height: 1.45),
    bodyMedium: body.bodyMedium?.copyWith(color: Palette.ink2, height: 1.45),
    bodySmall: body.bodySmall?.copyWith(color: Palette.muted, height: 1.4),
  );
  final radius = BorderRadius.circular(12);
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: Palette.paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.accent,
      primary: Palette.accent,
      onPrimary: Colors.white,
      primaryContainer: Palette.accentSoft,
      secondary: Palette.cta,
      surface: Palette.card,
      onSurface: Palette.ink,
      outline: Palette.line,
      error: Palette.red,
    ),
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: Palette.paper,
      foregroundColor: Palette.ink,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      titleTextStyle: display(20),
    ),
    cardTheme: CardThemeData(
      color: Palette.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Palette.line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: Palette.line)),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: Palette.blue, width: 2)),
      labelStyle: const TextStyle(color: Palette.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.cta,
        disabledBackgroundColor: const Color(0xFFF0B8B8),
        disabledForegroundColor: Colors.white,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.hostGrotesk(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: Color(0xFFCBD5E1)),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Palette.accent)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: Palette.cta, foregroundColor: Colors.white),
    dividerTheme: const DividerThemeData(color: Palette.line, space: 1),
  );
}

/// The CampusCare mark: a campus building in BMS blue, with a red tick for a fixed issue.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'CampusCare',
        image: true,
        child: CustomPaint(size: Size.square(size), painter: _MarkPainter()),
      );
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 40;
    canvas.scale(s);
    const tile = Rect.fromLTWH(0, 0, 40, 40);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tile, const Radius.circular(11)),
      Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Palette.bmsBlue, Palette.bmsBlueDeep]).createShader(tile),
    );
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..moveTo(9, 17)..lineTo(20, 10)..lineTo(31, 17), stroke);
    for (final x in [12.0, 17.0, 23.0, 28.0]) {
      canvas.drawLine(Offset(x, 18), Offset(x, 29), stroke);
    }
    canvas.drawLine(const Offset(10, 30), const Offset(30, 30), stroke);
    canvas.drawCircle(const Offset(31, 30), 6.5, Paint()..color = const Color(0xFFE03A3A));
    canvas.drawCircle(const Offset(31, 30), 6.5, Paint()..color = Palette.bmsBlueDeep..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawPath(
      Path()..moveTo(28.3, 30.1)..lineTo(30.2, 32)..lineTo(33.7, 28.4),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A small coloured note: tips, warnings and errors.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.error = false, this.icon});
  final String text;
  final bool error;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: error ? Palette.redSoft : Palette.sunk,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: error ? const Color(0xFFF2B8B5) : Palette.line),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon ?? (error ? Icons.error_outline : Icons.info_outline), size: 20, color: error ? Palette.red : Palette.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: error ? Palette.red : Palette.ink2, height: 1.4))),
        ]),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (label) {
      'Resolved' || 'Closed' => (Palette.greenSoft, Palette.green),
      'Pending verification' || 'Needs information' || 'On hold' || 'Reopening requested' => (Palette.amberSoft, Palette.amber),
      'Not confirmed' => (Palette.redSoft, Palette.red),
      _ => (Palette.blueSoft, Palette.blue),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title, body;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(color: Palette.accentSoft, shape: BoxShape.circle),
            child: Icon(icon, color: Palette.accent, size: 30),
          ),
          const SizedBox(height: 14),
          Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        ]),
      );
}

String shortDate(int ms) => ms == 0 ? '' : DateFormat('d MMM, h:mm a').format(DateTime.fromMillisecondsSinceEpoch(ms));

String timeAgo(int ms) {
  if (ms == 0) return '';
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  if (d.inDays < 7) return '${d.inDays} d ago';
  return DateFormat('d MMM').format(DateTime.fromMillisecondsSinceEpoch(ms));
}

IconData categoryIcon(String name) => switch (name) {
      'Electrical' => Icons.bolt_outlined,
      'Plumbing' || 'Drinking water' => Icons.water_drop_outlined,
      'Furniture' => Icons.chair_outlined,
      'Classroom technology' => Icons.tv_outlined,
      'Appliances' => Icons.kitchen_outlined,
      'Lifts' => Icons.elevator_outlined,
      'Gym equipment' => Icons.fitness_center_outlined,
      _ => Icons.build_outlined,
    };

/// The college site's section label: a short blue rule over small spaced capitals.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.rule = true});
  final String text;
  final bool rule;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (rule) Container(width: 30, height: 3, margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: Palette.bmsBlue, borderRadius: BorderRadius.circular(2))),
        Text(text.toUpperCase(), style: GoogleFonts.hostGrotesk(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 2.4, color: Palette.ink2)),
      ]);
}

/// Logo with the CampusCare name beside it, split by a thin red rule.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        BrandMark(size: size),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.only(left: 12),
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: Palette.cta, width: 2))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('CampusCare', style: GoogleFonts.hostGrotesk(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 0.3, color: Palette.bmsBlueDeep, height: 1.1)),
            const Text('Facility help desk', style: TextStyle(fontSize: 12, color: Palette.muted)),
          ]),
        ),
      ]);
}

/// Ids, times and phone numbers, as on the website.
TextStyle measured({double size = 13.5, Color color = Palette.ink}) => GoogleFonts.atkinsonHyperlegibleMono(fontSize: size, color: color);
