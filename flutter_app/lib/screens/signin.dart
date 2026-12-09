import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../state.dart';
import '../theme.dart';
import 'rooms.dart';

/// Sign in with a college or work email and the 6-digit code it receives. No password.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.state});
  final AppState state;
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  Json? _challenge;
  bool _busy = false;
  String _error = '';
  int _now = DateTime.now().millisecondsSinceEpoch;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _error = widget.state.error;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_challenge != null && mounted) setState(() => _now = DateTime.now().millisecondsSinceEpoch);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _validEmail => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());
  int get _wait => ((num_(_challenge, 'resendAt') - _now) / 1000).ceil().clamp(0, 999);
  bool get _expired => _challenge != null && num_(_challenge, 'expiresAt') > 0 && _now > num_(_challenge, 'expiresAt');

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final email = str(_challenge, 'email', _email.text.trim());
      final result = await widget.state.api.sendCode(email);
      setState(() {
        _challenge = {'email': email, ...result};
        _code.clear();
        _now = DateTime.now().millisecondsSinceEpoch;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_code.text.length != 6 || _challenge == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.state.api.verifyCode(str(_challenge, 'email'), str(_challenge, 'challengeId'), _code.text);
      await widget.state.connect();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sent = _challenge != null;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          children: [
            const Row(children: [Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(child: BrandHeader()))), SizedBox(width: 8), ThemeToggle(label: true)]),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 28),
            const Eyebrow('For campuses & workplaces'),
            const SizedBox(height: 14),
            Text(sent ? 'We sent you\na code' : 'Spotted something\nbroken on campus?', style: text.headlineLarge),
            const SizedBox(height: 12),
            Text(
              sent
                  ? 'Type the 6-digit code we emailed to ${str(_challenge, 'email')}. It works for 5 minutes.'
                  : 'Sign in with your college or work email, report it in a minute, and see when it gets fixed.',
              style: text.bodyLarge?.copyWith(color: Palette.ink2),
            ),
            const SizedBox(height: 28),
            ValueListenableBuilder<RoomTour?>(
              valueListenable: pendingRoom,
              builder: (context, room, _) => room == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 16), child: RoomNote(room: room, signedIn: false)),
            ),
            if (_error.isNotEmpty) ...[Note(_error, error: true), const SizedBox(height: 16)],
            if (!sent) ...[
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.send,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _validEmail && !_busy ? _send() : null,
                decoration: const InputDecoration(labelText: 'College or work email', hintText: 'you@organisation.com', prefixIcon: Icon(Icons.mail_outline)),
              ),
              const SizedBox(height: 12),
              const Note('Now piloting at BMSIT: use your @bmsit.in or @bmsit.ac.in address. Students can sign in once their batch has been added by the admin.'),
              const SizedBox(height: 20),
              FilledButton(onPressed: _busy || !_validEmail ? null : _send, child: _busy ? const _Spinner() : const Text('Send me a code')),
            ] else ...[
              TextField(
                controller: _code,
                autofocus: true,
                enabled: !_expired,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, letterSpacing: 14, fontWeight: FontWeight.w600),
                onChanged: (v) {
                  setState(() {});
                  if (v.length == 6 && !_busy) _verify();
                },
                decoration: const InputDecoration(counterText: '', hintText: '••••••'),
              ),
              const SizedBox(height: 10),
              Text(_expired ? 'That code has expired, ask for a new one below.' : "Not there? Have a look in spam. Please don't share this code with anyone.",
                  style: text.bodySmall),
              const SizedBox(height: 20),
              FilledButton(onPressed: _busy || _expired || _code.text.length != 6 ? null : _verify, child: _busy ? const _Spinner() : const Text('Sign in')),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: _busy || _wait > 0 ? null : _send, child: Text(_wait > 0 ? 'Send a new code in ${_wait}s' : 'Send a new code')),
              TextButton(
                onPressed: _busy ? null : () => setState(() {
                  _challenge = null;
                  _code.clear();
                  _error = '';
                }),
                child: const Text('Use a different email'),
              ),
            ],
            const SizedBox(height: 28),
            if (!sent) ...[const _ReportKinds(), const SizedBox(height: 24), const _CampusCard(), const SizedBox(height: 24)],
            Text('No password needed. We only ask for your location when you report a new problem.', style: text.bodySmall),
            const SizedBox(height: 6),
            Text('CampusCare · the facility help desk for colleges and workplaces. Pilot campus: BMSIT, Bengaluru.', style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Palette.onAccent));
}

class _ReportKinds extends StatelessWidget {
  const _ReportKinds();
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(),
        const SizedBox(height: 20),
        const Eyebrow('What you can report', rule: false),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in categories)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: Palette.paper, borderRadius: BorderRadius.circular(99), border: Border.all(color: Palette.line)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(categoryIcon(c), size: 15, color: Palette.bmsBlue),
                const SizedBox(width: 6),
                Text(c == 'Other' ? 'Anything else' : c, style: TextStyle(fontSize: 12.5, color: Palette.ink2)),
              ]),
            ),
        ]),
      ]);
}

/// The college's own card: BMS blue with its red and blue glow, and the published campus contacts.
class _CampusCard extends StatelessWidget {
  const _CampusCard();
  @override
  Widget build(BuildContext context) {
    const white70 = TextStyle(color: Color(0xD9FFFFFF), fontSize: 13.5);
    Widget row(String label, String value) => Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0x33FFFFFF)))),
          child: Row(children: [
            Expanded(child: Text(label, style: white70)),
            Text(value, style: measured(color: Colors.white)),
          ]),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1550F0), Color(0xFF1A3C9E)])),
        child: Stack(children: [
          Positioned(
            right: -70,
            bottom: -90,
            child: Container(
              width: 240,
              height: 240,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0x88FF3B3B), Color(0x00FF3B3B)])),
            ),
          ),
          Positioned(
            right: -50,
            top: -60,
            child: Container(width: 180, height: 180, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x29FFFFFF)))),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('PILOT CAMPUS', style: TextStyle(color: Color(0xD9FFFFFF), fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 2.4)),
              const SizedBox(height: 8),
              Text('BMS Institute of Technology & Management', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white, fontSize: 21)),
              const SizedBox(height: 6),
              const Text('Doddaballapur Main Road, Avalahalli, Yelahanka, Bengaluru 560119.', style: white70),
              const SizedBox(height: 16),
              row('College office', '080-26146829'),
              row('Hostel enquiries', '9741590336'),
              row('IT services', 'itcell@bmsit.in'),
              row('Women helpline, 24 h', '080-26146852'),
            ]),
          ),
        ]),
      ),
    );
  }
}
