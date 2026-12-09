import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:app_links/app_links.dart';

import 'api.dart';
import 'screens/home.dart';
import 'screens/rooms.dart';
import 'screens/signin.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await themeSwitch.load();
  final state = AppState(await Api.open());
  // A room's QR code holds the website link; on Android that link opens the app when it's installed.
  AppLinks().uriLinkStream.listen((uri) {
    final room = roomFromLink(uri.toString());
    if (room != null) pendingRoom.value = room;
  }, onError: (_) {});
  runApp(CampusCareApp(state: state));
  state.start();
}

class CampusCareApp extends StatelessWidget {
  const CampusCareApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: themeSwitch,
        builder: (context, dark, _) => _app(dark),
      );

  Widget _app(bool dark) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Palette.paper,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    ));
    return MaterialApp(
      title: 'CampusCare',
      debugShowCheckedModeBanner: false,
      theme: campusTheme(),
      home: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          if (state.starting) return const _Splash();
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: state.signedIn ? HomeScreen(key: const ValueKey('home'), state: state) : SignInScreen(key: const ValueKey('signin'), state: state),
          );
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [BrandMark(size: 72), SizedBox(height: 20), CircularProgressIndicator(color: Palette.accent)])),
      );
}
