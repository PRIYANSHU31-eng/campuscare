import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

/// One theme's colours, taken from the website's tokens (app/tokens.css) so the app and site match.
class ThemeColors {
  const ThemeColors({
    required this.paper, required this.card, required this.sunk, required this.ink, required this.ink2, required this.muted,
    required this.line, required this.edge, required this.accent, required this.onAccent, required this.accentSoft,
    required this.bmsBlue, required this.bmsBlueDeep, required this.blue, required this.blueSoft, required this.green,
    required this.greenSoft, required this.red, required this.redSoft, required this.amber, required this.amberSoft,
    required this.logoTile, required this.logoRoof, required this.logoBlue, required this.logoInk, required this.logoCare, required this.logoTagline,
  });
  final Color paper, card, sunk, ink, ink2, muted, line, edge, accent, onAccent, accentSoft, bmsBlue, bmsBlueDeep, blue, blueSoft,
      green, greenSoft, red, redSoft, amber, amberSoft, logoTile, logoRoof, logoBlue, logoInk, logoCare, logoTagline;
}

/// Light: warm paper, near-black ink, and the logo's blue for every action.
const lightColors = ThemeColors(
  paper: Color(0xFFF3F0EA), card: Color(0xFFFCFBF8), sunk: Color(0xFFECE7DF), ink: Color(0xFF15171C), ink2: Color(0xFF474C55),
  muted: Color(0xFF5F646D), line: Color(0xFFDDD6CB), edge: Color(0xFFCFC7BA), accent: Color(0xFF1550F0), onAccent: Color(0xFFFFFFFF),
  accentSoft: Color(0xFFE1E8FD), bmsBlue: Color(0xFF1550F0), bmsBlueDeep: Color(0xFF1A3C9E), blue: Color(0xFF1D4B6E), blueSoft: Color(0xFFE2ECF4),
  green: Color(0xFF1B6034), greenSoft: Color(0xFFDCF0E2), red: Color(0xFF972818), redSoft: Color(0xFFFADFDA), amber: Color(0xFF8A5A00),
  amberSoft: Color(0xFFFBEFD5), logoTile: Color(0xFFE6ECFF), logoRoof: Color(0xFF7C95F9), logoBlue: Color(0xFF1550F0),
  logoInk: Color(0xFF121A2B), logoCare: Color(0xFF1550F0), logoTagline: Color(0xFF4A5363),
);

/// Dark: Rohit's graphite Console theme, with amber for the main action, as on the website.
const darkColors = ThemeColors(
  paper: Color(0xFF0D1013), card: Color(0xFF15191C), sunk: Color(0xFF06080B), ink: Color(0xFFECEFF2), ink2: Color(0xFFC3C8CC),
  muted: Color(0xFF9DA2A8), line: Color(0xFF2D3135), edge: Color(0xFF484E54), accent: Color(0xFFF7B83D), onAccent: Color(0xFF1C0E00),
  accentSoft: Color(0xFF38280A), bmsBlue: Color(0xFF4F7BFF), bmsBlueDeep: Color(0xFFA9BCFF), blue: Color(0xFF6EBCFC), blueSoft: Color(0xFF142E43),
  green: Color(0xFF61CB7C), greenSoft: Color(0xFF162519), red: Color(0xFFF66D67), redSoft: Color(0xFF2F1A18), amber: Color(0xFFF7B83D),
  amberSoft: Color(0xFF38280A), logoTile: Color(0xFF1B2433), logoRoof: Color(0xFFA9BCFF), logoBlue: Color(0xFF4F7BFF),
  logoInk: Color(0xFFECEFF2), logoCare: Color(0xFFA9BCFF), logoTagline: Color(0xFFA9B3C4),
);

/// The colours of the theme in use. Switching theme rebuilds every screen, so these are read fresh.
class Palette {
  static bool dark = false;
  static ThemeColors get current => dark ? darkColors : lightColors;
  static Color get paper => current.paper;
  static Color get card => current.card;
  static Color get sunk => current.sunk;
  static Color get ink => current.ink;
  static Color get ink2 => current.ink2;
  static Color get muted => current.muted;
  static Color get line => current.line;
  static Color get edge => current.edge;
  static Color get accent => current.accent;
  static Color get onAccent => current.onAccent;
  static Color get accentSoft => current.accentSoft;
  static Color get bmsBlue => current.bmsBlue;
  static Color get bmsBlueDeep => current.bmsBlueDeep;
  /// The main action ("Report a problem"): the logo's blue in light, amber in dark, as on the website.
  static Color get cta => current.accent;
  static Color get ctaSoft => current.accentSoft;
  static Color get blue => current.blue;
  static Color get blueSoft => current.blueSoft;
  static Color get green => current.green;
  static Color get greenSoft => current.greenSoft;
  static Color get red => current.red;
  static Color get redSoft => current.redSoft;
  static Color get amber => current.amber;
  static Color get amberSoft => current.amberSoft;
  static const logoAmber = Color(0xFFF7B83D);
}

/// Light or dark, remembered on this phone. Light is the default, as on the website.
class ThemeSwitch extends ValueNotifier<bool> {
  ThemeSwitch() : super(false);
  Future<File> get _file async => File('${(await getApplicationSupportDirectory()).path}/theme');

  Future<void> load() async {
    try {
      final f = await _file;
      if (await f.exists()) value = (await f.readAsString()).trim() == 'dark';
    } catch (_) {}
    Palette.dark = value;
  }

  Future<void> toggle() async {
    value = !value;
    Palette.dark = value;
    // Every screen reads Palette directly, so rebuild all of them; their state (scroll, open screens) stays.
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }
    WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
    try {
      await (await _file).writeAsString(value ? 'dark' : 'light');
    } catch (_) {}
  }
}

final themeSwitch = ThemeSwitch();

/// The light/dark switch, as in the website's header.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, this.label = false});
  final bool label;
  @override
  Widget build(BuildContext context) {
    final dark = Palette.dark;
    final text = dark ? 'Light theme' : 'Dark theme';
    final icon = Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 18);
    if (!label) return IconButton(onPressed: themeSwitch.toggle, tooltip: 'Switch to ${text.toLowerCase()}', icon: icon, color: Palette.ink2);
    return OutlinedButton.icon(
      onPressed: themeSwitch.toggle,
      icon: icon,
      label: Text(text),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14), shape: const StadiumBorder(), foregroundColor: Palette.ink),
    );
  }
}

ThemeData campusTheme() {
  // Rohit's faces, the same as the website: Host Grotesk to read, Atkinson Hyperlegible Mono for ids and times.
  final body = GoogleFonts.hostGroteskTextTheme(Palette.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme);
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
  final brightness = Palette.dark ? Brightness.dark : Brightness.light;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: Palette.paper,
    colorScheme: ColorScheme.fromSeed(
      brightness: brightness,
      seedColor: Palette.accent,
      primary: Palette.accent,
      onPrimary: Palette.onAccent,
      primaryContainer: Palette.accentSoft,
      secondary: Palette.cta,
      onSecondary: Palette.onAccent,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Palette.line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: Palette.line)),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: Palette.edge)),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: Palette.blue, width: 2)),
      labelStyle: TextStyle(color: Palette.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.cta,
        disabledBackgroundColor: Palette.ctaSoft,
        disabledForegroundColor: Palette.muted,
        foregroundColor: Palette.onAccent,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.hostGrotesk(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: Palette.edge),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Palette.accent)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: Palette.cta, foregroundColor: Palette.onAccent),
    snackBarTheme: SnackBarThemeData(backgroundColor: Palette.ink, contentTextStyle: TextStyle(color: Palette.paper)),
    dialogTheme: DialogThemeData(backgroundColor: Palette.card),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: Palette.card),
    popupMenuTheme: PopupMenuThemeData(color: Palette.card),
    chipTheme: ChipThemeData(backgroundColor: Palette.card, side: BorderSide(color: Palette.line)),
    dividerTheme: DividerThemeData(color: Palette.line, space: 1),
  );
}

/// The CampusCare logo, the same drawing as the website's: a house, a block, a person and a tool on one ground line.
/// [size] is its height; it is 100:76 wide.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'CampusCare',
        image: true,
        child: CustomPaint(size: Size(size * 100 / 76, size), painter: _MarkPainter(Palette.current)),
      );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.c);
  final ThemeColors c;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / 76);
    canvas.translate(3, 3); // the drawing's viewBox starts at -3, -3
    Paint fill(Color color) => Paint()..color = color;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -3, 100, 76), const Radius.circular(14)), fill(c.logoTile));
    canvas.drawPath(Path()..moveTo(6, 44)..lineTo(17, 34)..lineTo(28, 44)..close(), fill(c.logoRoof));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(const Rect.fromLTRB(8, 44, 26, 60))
        ..addRect(const Rect.fromLTRB(14.5, 50, 19.5, 60)),
      fill(c.logoBlue),
    );
    final block = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTRB(30, 10, 48, 60));
    for (final y in [15.0, 24.0, 33.0, 42.0]) {
      block.addRect(Rect.fromLTWH(34, y, 4, 5));
      block.addRect(Rect.fromLTWH(40, y, 4, 5));
    }
    canvas.drawPath(block, fill(c.logoInk));
    canvas.drawCircle(const Offset(60, 38.5), 5.5, fill(c.logoBlue));
    canvas.drawPath(
      Path()
        ..moveTo(52, 60)
        ..lineTo(52, 53)
        ..arcToPoint(const Offset(59, 46), radius: const Radius.circular(7))
        ..lineTo(61, 46)
        ..arcToPoint(const Offset(68, 53), radius: const Radius.circular(7))
        ..lineTo(68, 60)
        ..close(),
      fill(c.logoBlue),
    );
    canvas.drawPath(Path()..moveTo(76, 6)..lineTo(80, 6)..lineTo(79.25, 12.5)..lineTo(76.75, 12.5)..close(), fill(c.logoInk));
    canvas.drawRect(const Rect.fromLTWH(76.75, 12, 2.5, 26), fill(c.logoInk));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(74.5, 37, 7, 6), const Radius.circular(1)), fill(c.logoInk));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(72, 42, 12, 18), const Radius.circular(2)), fill(Palette.logoAmber));
    canvas.drawRect(const Rect.fromLTWH(6, 60, 82, 4), fill(c.logoInk));
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.c != c;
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
            decoration: BoxDecoration(color: Palette.accentSoft, shape: BoxShape.circle),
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

/// The logo with its name and "Report · Verify · Fixed" beside it, as in the website's header.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = Palette.current, h = size;
    final word = GoogleFonts.redHatDisplay(fontSize: h * 9.5 / 48, fontWeight: FontWeight.w700, letterSpacing: h * 9.5 / 48 * 0.2, color: c.logoTagline, height: 1);
    Widget dot() => Container(width: h / 16, height: h / 16, color: Palette.logoAmber);
    return Semantics(
      label: 'CampusCare: report, verify, fixed',
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          BrandMark(size: h),
          SizedBox(width: h * 0.25),
          IntrinsicWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text.rich(
                TextSpan(children: [const TextSpan(text: 'Campus'), TextSpan(text: 'Care', style: TextStyle(color: c.logoCare))]),
                maxLines: 1,
                style: GoogleFonts.redHatDisplay(fontSize: h * 28 / 48, fontWeight: FontWeight.w900, letterSpacing: h * 28 / 48 * -0.025, color: c.logoInk, height: 0.95),
              ),
              SizedBox(height: h * 5 / 48),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('REPORT', style: word), dot(), Text('VERIFY', style: word), dot(), Text('FIXED', style: word)]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Ids, times and phone numbers, as on the website.
TextStyle measured({double size = 13.5, Color? color}) => GoogleFonts.atkinsonHyperlegibleMono(fontSize: size, color: color ?? Palette.ink);
