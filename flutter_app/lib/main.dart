import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'screens/home.dart';
import 'screens/signin.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark));
  final state = AppState(await Api.open());
  runApp(CampusCareApp(state: state));
  state.start();
}

class CampusCareApp extends StatelessWidget {
  const CampusCareApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => MaterialApp(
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

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [BrandMark(size: 72), SizedBox(height: 20), CircularProgressIndicator(color: Palette.accent)])),
      );
}
