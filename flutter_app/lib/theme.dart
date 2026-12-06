import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// The same warm "campus notebook" palette as the website.
class Palette {
  static const paper = Color(0xFFFAF6EF);
  static const card = Color(0xFFFFFDF9);
  static const sunk = Color(0xFFF2EBE0);
  static const ink = Color(0xFF2E241E);
  static const ink2 = Color(0xFF4F433B);
  static const muted = Color(0xFF6E6259);
  static const line = Color(0xFFEADFD0);
  static const brick = Color(0xFFB0432F);
  static const brickSoft = Color(0xFFF8E4DC);
  static const sun = Color(0xFFE9B949);
  static const blue = Color(0xFF2F5C8F);
  static const blueSoft = Color(0xFFE6EEF7);
  static const green = Color(0xFF2F7A4F);
  static const greenSoft = Color(0xFFE3F2E8);
  static const red = Color(0xFFB3261E);
  static const redSoft = Color(0xFFFBE7E5);
  static const amber = Color(0xFF8A5A00);
  static const amberSoft = Color(0xFFFBF0D6);
}

ThemeData campusTheme() {
  final body = GoogleFonts.publicSansTextTheme();
  TextStyle serif(double size, [FontWeight w = FontWeight.w600]) =>
      GoogleFonts.fraunces(fontSize: size, fontWeight: w, color: Palette.ink, height: 1.15);
  final text = body.copyWith(
    headlineLarge: serif(32),
    headlineMedium: serif(26),
    headlineSmall: serif(22),
    titleLarge: serif(20),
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
      seedColor: Palette.brick,
      primary: Palette.brick,
      onPrimary: Colors.white,
      primaryContainer: Palette.brickSoft,
      secondary: Palette.sun,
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
      titleTextStyle: serif(20),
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
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: Color(0xFFD9CBB8))),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: Palette.blue, width: 2)),
      labelStyle: const TextStyle(color: Palette.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.brick,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.publicSans(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: Color(0xFFD9CBB8)),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Palette.brick)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: Palette.brick, foregroundColor: Colors.white),
    dividerTheme: const DividerThemeData(color: Palette.line, space: 1),
  );
}

/// The CampusCare mark: a campus building under a roof, with a small yellow tick for a fixed issue.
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
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 40, 40), const Radius.circular(11)), Paint()..color = Palette.brick);
    final stroke = Paint()
      ..color = Palette.card
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..moveTo(9, 17)..lineTo(20, 10)..lineTo(31, 17), stroke);
    for (final x in [12.0, 17.0, 23.0, 28.0]) {
      canvas.drawLine(Offset(x, 18), Offset(x, 29), stroke);
    }
    canvas.drawLine(const Offset(10, 30), const Offset(30, 30), stroke);
    canvas.drawCircle(const Offset(31, 30), 6.5, Paint()..color = Palette.sun);
    canvas.drawCircle(const Offset(31, 30), 6.5, Paint()..color = Palette.brick..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawPath(
      Path()..moveTo(28.3, 30.1)..lineTo(30.2, 32)..lineTo(33.7, 28.4),
      Paint()
        ..color = Palette.ink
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
          border: Border.all(color: error ? const Color(0xFFE8B4AE) : Palette.line),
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
            decoration: const BoxDecoration(color: Palette.brickSoft, shape: BoxShape.circle),
            child: Icon(icon, color: Palette.brick, size: 30),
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
