import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../state.dart';
import '../theme.dart';

/// Sign in with a BMSIT email and the 6-digit code it receives. No password.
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

  bool get _validEmail => RegExp(r'^[^@\s]+@bmsit\.(in|ac\.in)$', caseSensitive: false).hasMatch(_email.text.trim());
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
            const Align(alignment: Alignment.centerLeft, child: BrandMark(size: 52)),
            const SizedBox(height: 36),
            Text(sent ? 'We sent you\na code' : 'Spotted something\nbroken on campus?', style: text.headlineLarge),
            const SizedBox(height: 12),
            Text(
              sent
                  ? 'Type the 6-digit code we emailed to ${str(_challenge, 'email')}. It works for 5 minutes.'
                  : 'Sign in with your BMSIT email, report it in a minute, and see when it gets fixed.',
              style: text.bodyLarge?.copyWith(color: Palette.ink2),
            ),
            const SizedBox(height: 28),
            if (_error.isNotEmpty) ...[Note(_error, error: true), const SizedBox(height: 16)],
            if (!sent) ...[
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.send,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _validEmail && !_busy ? _send() : null,
                decoration: const InputDecoration(labelText: 'BMSIT email', hintText: 'yourname@bmsit.in', prefixIcon: Icon(Icons.mail_outline)),
              ),
              const SizedBox(height: 12),
              const Note('Use your @bmsit.in or @bmsit.ac.in address. Students can sign in once their batch has been added by the admin.'),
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
            Text('No password needed. We only ask for your location when you report a new problem.', style: text.bodySmall),
            const SizedBox(height: 6),
            Text('Made for BMSIT students and staff · campus pilot', style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white));
}
