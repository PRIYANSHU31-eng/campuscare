import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../algorithms.dart';
import '../api.dart';
import '../state.dart';
import '../theme.dart';
import 'rooms.dart';

/// Three short steps: where you are, what's wrong, a photo. Returns the new complaint id.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.state, this.room});
  final AppState state;

  /// Set when the report started from a room's QR code: that room is filled in and named in the report.
  final RoomTour? room;
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  int _step = 0;
  bool _busy = false;
  String _error = '';

  String _site = '';
  String _session = '';
  List<Json> _candidates = [];
  String _building = '', _floor = '', _location = '';
  String _category = categories.first;
  late final _item = TextEditingController(text: widget.room == null ? '' : '${widget.room!.name}, ');
  final _title = TextEditingController();
  final _details = TextEditingController();
  String _visibility = 'shared';

  Uint8List? _photo;
  int _receivedAt = 0;
  double _accuracy = 0;
  Timer? _tick;
  int _now = DateTime.now().millisecondsSinceEpoch;

  AppState get s => widget.state;

  // The same Naive Bayes model as the website's report form: the seed and campus-style examples plus this
  // campus's verified complaints. Built once, when the form opens.
  late final NaiveBayes _model = campusModel(s.tickets
      .where((t) => str(t, 'verification') == 'verified')
      .map((t) => ('${str(t, 'title')} ${str(t, 'item')}', str(t, 'category'))));
  ClassifierResult? _guess;

  void _suggest() {
    final draft = '${_title.text} ${_item.text} ${_details.text}';
    final next = tokenize(draft).length >= 2 ? _model.predict(draft) : null;
    if (next?.top?.label != _guess?.top?.label || (next?.top?.probability ?? 0) != (_guess?.top?.probability ?? 0)) setState(() => _guess = next);
  }

  @override
  void initState() {
    super.initState();
    for (final c in [_item, _title, _details]) {
      c.addListener(_suggest);
    }
    if (s.sites.isNotEmpty) _site = str(s.sites.first, 'id');
    if (str(s.organisation, 'type') == 'School') _visibility = 'private';
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_receivedAt > 0 && mounted) setState(() => _now = DateTime.now().millisecondsSinceEpoch);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _item.dispose();
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<Json> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw ApiException(0, "Your phone's location is off. Turn it on and try again.");
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      throw ApiException(0, 'We need your precise location for a new report. You can still follow complaints without it.');
    }
    final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: Duration(seconds: 30)))
        .catchError((_) => throw ApiException(0, "Couldn't get a fresh location. Step outside or near a window and try again."));
    if (p.isMocked) throw ApiException(0, "A fake location app is on. Please use your phone's real location.");
    return {'latitude': p.latitude, 'longitude': p.longitude, 'accuracy': p.accuracy, 'timestamp': p.timestamp.millisecondsSinceEpoch};
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _locate() => _run(() async {
        final pos = await _position();
        final r = await s.act('start_report', {'siteId': _site, 'position': pos});
        final c = list(r, 'candidates');
        setState(() {
          _session = str(r, 'sessionId');
          _candidates = c;
          _building = c.length == 1 ? str(c.first, 'id') : '';
          _floor = '';
          _location = '';
          final room = widget.room;
          if (room != null) {
            final b = c.where((x) => room.building.hasMatch(str(x, 'name'))).firstOrNull;
            if (b != null) _building = str(b, 'id');
            final here = s.locations.where((l) => str(l, 'building_id') == _building).toList();
            final floors = here.map((l) => str(l, 'floor')).toSet().toList();
            _floor = floors.where((f) => room.floor?.hasMatch(f) ?? false).firstOrNull ?? (floors.length == 1 ? floors.first : '');
            final rooms = here.where((l) => str(l, 'floor') == _floor).toList();
            final pick = rooms.where((l) => room.room?.hasMatch(str(l, 'name')) ?? false).firstOrNull ?? (rooms.length == 1 ? rooms.first : null);
            _location = pick == null ? '' : str(pick, 'id');
          }
          _receivedAt = 0;
          _step = 1;
        });
      });

  void _takePhoto() => _run(() async {
        final shot = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, maxHeight: 1600, imageQuality: 84, requestFullMetadata: false);
        if (shot == null) throw ApiException(0, 'No photo was taken. Tap the camera to try again.');
        final bytes = await shot.readAsBytes();
        setState(() {
          _photo = bytes;
          _receivedAt = 0;
        });
        final pos = await _position();
        final r = await s.api.uploadPhoto(org: s.orgId, session: _session, location: _location, position: pos, jpeg: bytes);
        setState(() {
          _receivedAt = num_(r, 'receivedAt');
          _accuracy = dbl(r, 'accuracy');
          _now = DateTime.now().millisecondsSinceEpoch;
        });
      });

  /// A report from a room's QR code says so at the end, so staff know where it came from (as on the website).
  String _withRoom(String details) {
    final room = widget.room;
    if (room == null) return details;
    final where = '\n\nReported from the QR code at ${room.name} (${room.place}).';
    return (details.length > 3000 - where.length ? details.substring(0, 3000 - where.length) : details) + where;
  }

  void _submit() => _run(() async {
        final r = await s.act('submit', {
          'sessionId': _session,
          'locationId': _location,
          'title': _title.text.trim(),
          'description': _withRoom(_details.text.trim()),
          'item': _item.text.trim(),
          'category': _category,
          'visibility': _visibility,
        });
        if (mounted) Navigator.pop(context, str(r, 'id'));
      });

  void _next() {
    if (_location.isEmpty) return setState(() => _error = 'Pick the building, floor and room first.');
    if (_item.text.trim().isEmpty) return setState(() => _error = 'Tell us which item is broken (for example "ceiling fan").');
    if (_title.text.trim().length < 8) return setState(() => _error = 'Give it a short title, at least 8 characters.');
    if (_details.text.trim().length < 15) return setState(() => _error = 'Add a little more detail, at least 15 characters.');
    setState(() {
      _error = '';
      _step = 2;
      _receivedAt = 0;
    });
  }

  bool get _fresh => _receivedAt > 0 && _now - _receivedAt < 115000;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_busy && _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && _step > 0) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Report a problem')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
            _Steps(current: _step),
            const SizedBox(height: 18),
            if (_busy) Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator(color: Palette.accent, backgroundColor: Palette.accentSoft)),
            if (widget.room case final room?) ...[RoomNote(room: room, signedIn: true), const SizedBox(height: 14)],
            if (_error.isNotEmpty) ...[Note(_error, error: true), const SizedBox(height: 14)],
            ...switch (_step) {
              0 => _whereStep(text),
              1 => _whatStep(text),
              _ => _photoStep(text),
            },
          ]),
        ),
      ),
    );
  }

  List<Widget> _whereStep(TextTheme text) => [
        const Eyebrow('Step 1 of 3 · Where'),
        const SizedBox(height: 12),
        Text("First, let's check you're on campus", style: text.headlineSmall),
        const SizedBox(height: 8),
        Text('We only check your location for new reports. It helps staff trust the report and find the spot.', style: text.bodyMedium),
        const SizedBox(height: 20),
        if (s.sites.isEmpty)
          const Note('No campus has been set up yet. Ask the CampusCare admin to add one.')
        else if (s.sites.length > 1) ...[
          DropdownButtonFormField<String>(
            initialValue: _site.isEmpty ? null : _site,
            decoration: const InputDecoration(labelText: 'Campus'),
            items: [for (final x in s.sites) DropdownMenuItem(value: str(x, 'id'), child: Text(str(x, 'name')))],
            onChanged: (v) => setState(() => _site = v ?? ''),
          ),
          const SizedBox(height: 16),
        ],
        FilledButton.icon(
          onPressed: _busy || _site.isEmpty ? null : _locate,
          icon: const Icon(Icons.my_location),
          label: Text(_busy ? 'Finding you…' : 'Use my location'),
        ),
        const SizedBox(height: 20),
        Note('Is it dangerous (sparks, smoke, flooding)? Stay away and call ${str(s.organisation, 'emergency_contact', 'campus security')} first. Never go near a hazard for a photo.',
            icon: Icons.warning_amber_rounded),
      ];

  List<Widget> _whatStep(TextTheme text) {
    final floors = s.locations.where((l) => str(l, 'building_id') == _building).map((l) => str(l, 'floor')).toSet().toList();
    final rooms = s.locations.where((l) => str(l, 'building_id') == _building && str(l, 'floor') == _floor).toList();
    final room = rooms.where((r) => str(r, 'id') == _location).firstOrNull;
    final similar = s.tickets
        .where((t) => str(t, 'location_id') == _location && str(t, 'category') == _category && !isDone(t))
        .take(3)
        .toList();
    return [
      const Eyebrow('Step 2 of 3 · What'),
      const SizedBox(height: 12),
      Text("What's broken, and where?", style: text.headlineSmall),
      const SizedBox(height: 6),
      Text("You're on campus. GPS can't tell floors apart, so pick the exact spot.", style: text.bodyMedium),
      const SizedBox(height: 18),
      DropdownButtonFormField<String>(
        initialValue: _building.isEmpty ? null : _building,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Building'),
        items: [for (final c in _candidates) DropdownMenuItem(value: str(c, 'id'), child: Text(str(c, 'name') + (flag(c, 'confident') ? '  (closest)' : '')))],
        onChanged: (v) => setState(() {
          _building = v ?? '';
          _floor = '';
          _location = '';
        }),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        key: ValueKey('floor$_building'),
        initialValue: _floor.isEmpty ? null : _floor,
        decoration: const InputDecoration(labelText: 'Floor'),
        items: [for (final f in floors) DropdownMenuItem(value: f, child: Text(f))],
        onChanged: (v) => setState(() {
          _floor = v ?? '';
          _location = '';
        }),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        key: ValueKey('room$_building$_floor'),
        initialValue: _location.isEmpty ? null : _location,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Room or area'),
        items: [for (final r in rooms) DropdownMenuItem(value: str(r, 'id'), child: Text(str(r, 'name')))],
        onChanged: (v) => setState(() => _location = v ?? ''),
      ),
      const SizedBox(height: 18),
      TextField(controller: _item, maxLength: 200, decoration: const InputDecoration(labelText: 'Which item?', hintText: 'e.g. ceiling fan near the door', counterText: '')),
      const SizedBox(height: 12),
      TextField(controller: _title, maxLength: 160, decoration: const InputDecoration(labelText: 'Short title', hintText: 'e.g. Fan not spinning in room 204', counterText: '')),
      const SizedBox(height: 12),
      TextField(
        controller: _details,
        minLines: 3,
        maxLines: 6,
        maxLength: 3000,
        decoration: const InputDecoration(labelText: 'What happened?', hintText: 'Since when, how bad, anything staff should know', alignLabelWithHint: true),
      ),
      const SizedBox(height: 18),
      Text('Type of problem', style: text.titleMedium),
      if (_guess?.top case final top? when top.probability >= 0.35) ...[
        const SizedBox(height: 14),
        _Suggestion(result: _guess!, chosen: _category, onUse: () => setState(() => _category = top.label)),
      ],
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in categories)
          ChoiceChip(
            avatar: Icon(categoryIcon(c), size: 18, color: _category == c ? Palette.onAccent : Palette.accent),
            label: Text(c),
            selected: _category == c,
            showCheckmark: false,
            selectedColor: Palette.accent,
            backgroundColor: Palette.card,
            side: BorderSide(color: Palette.line),
            labelStyle: TextStyle(color: _category == c ? Palette.onAccent : Palette.ink2),
            onSelected: (_) => setState(() => _category = c),
          ),
      ]),
      if (str(s.organisation, 'type') != 'School' && !flag(room, 'private')) ...[
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _visibility == 'private',
          activeThumbColor: Palette.accent,
          onChanged: (v) => setState(() => _visibility = v ? 'private' : 'shared'),
          title: const Text('Keep this private'),
          subtitle: const Text('Others will only see that the room has an issue, not your details.'),
        ),
      ],
      if (similar.isNotEmpty) ...[
        const SizedBox(height: 8),
        Card(
          color: Palette.amberSoft,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Someone may have reported this already', style: text.titleMedium),
              const SizedBox(height: 6),
              for (final t in similar) Text('• ${str(t, 'ticket_no')}: ${str(t, 'title')} (${statusOf(t)})', style: text.bodyMedium),
              const SizedBox(height: 6),
              Text('If it is the same fault, you can skip reporting it again.', style: text.bodySmall),
            ]),
          ),
        ),
      ],
      const SizedBox(height: 20),
      FilledButton(onPressed: _busy ? null : _next, child: const Text('Next: take a photo')),
      TextButton(onPressed: _busy ? null : () => setState(() => _step = 0), child: const Text('Check my location again')),
    ];
  }

  List<Widget> _photoStep(TextTheme text) {
    final left = ((115000 - (_now - _receivedAt)) / 1000).ceil().clamp(0, 115);
    return [
      const Eyebrow('Step 3 of 3 · Photo'),
      const SizedBox(height: 12),
      Text('Snap a photo of it', style: text.headlineSmall),
      const SizedBox(height: 6),
      Text('Show the broken item and a bit of what is around it. Please keep people out of the shot.', style: text.bodyMedium),
      const SizedBox(height: 18),
      GestureDetector(
        onTap: _busy ? null : _takePhoto,
        child: Container(
          height: 240,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Palette.sunk, borderRadius: BorderRadius.circular(18), border: Border.all(color: Palette.line, width: 1.5)),
          child: _photo != null
              ? Image.memory(_photo!, fit: BoxFit.cover, width: double.infinity)
              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.photo_camera_outlined, size: 44, color: Palette.accent),
                  const SizedBox(height: 8),
                  Text('Tap to open the camera', style: text.titleMedium),
                ]),
        ),
      ),
      const SizedBox(height: 12),
      if (_photo != null) OutlinedButton.icon(onPressed: _busy ? null : _takePhoto, icon: const Icon(Icons.refresh), label: const Text('Retake photo')),
      if (_receivedAt > 0) ...[
        const SizedBox(height: 12),
        _fresh
            ? Note('Photo and location received (±${_accuracy.round()} m). Send it within $left seconds.', icon: Icons.check_circle_outline)
            : const Note('That photo is too old now. Please take a fresh one.', error: true),
      ],
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          leading: Icon(categoryIcon(_category), color: Palette.accent),
          title: Text(_title.text.trim()),
          subtitle: Text(_item.text.trim()),
        ),
      ),
      const SizedBox(height: 20),
      FilledButton(onPressed: _busy || !_fresh ? null : _submit, child: Text(_busy ? 'Sending…' : 'Send report')),
      TextButton(onPressed: _busy ? null : () => setState(() => _step = 1), child: const Text('Edit details')),
      const SizedBox(height: 4),
      Text('Staff look at the photo and location before sending someone. They help, but do not prove the fault on their own.', style: text.bodySmall),
    ];
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.current});
  final int current;
  @override
  Widget build(BuildContext context) {
    const labels = ['Where', 'What', 'Photo'];
    return Row(children: [
      for (var i = 0; i < 3; i++) ...[
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 5,
              decoration: BoxDecoration(color: i <= current ? Palette.accent : Palette.line, borderRadius: BorderRadius.circular(9)),
            ),
            const SizedBox(height: 6),
            Text('${i + 1}. ${labels[i]}', style: TextStyle(fontSize: 13, fontWeight: i == current ? FontWeight.w700 : FontWeight.w500, color: i <= current ? Palette.accent : Palette.muted)),
          ]),
        ),
        if (i < 2) const SizedBox(width: 8),
      ],
    ]);
  }
}

/// Shows the category the classifier picked, how sure it is, and the words that decided it.
class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.result, required this.chosen, required this.onUse});
  final ClassifierResult result;
  final String chosen;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final top = result.top!;
    final picked = top.label == chosen;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Palette.accentSoft, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(Icons.auto_awesome_outlined, color: Palette.accent, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Looks like ${top.label} · ${(top.probability * 100).round()}% sure', style: text.titleSmall?.copyWith(color: Palette.accent)),
            if (result.evidence.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text('Because of: ${result.evidence.map((e) => '"${e.word}"').join(', ')}', style: text.bodySmall),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        picked
            ? Icon(Icons.check_circle, color: Palette.green)
            : TextButton(onPressed: onUse, child: const Text('Use')),
      ]),
    );
  }
}
