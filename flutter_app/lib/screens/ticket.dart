import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../theme.dart';
import 'insights.dart';

class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.state, required this.ticketId});
  final AppState state;
  final String ticketId;
  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  Json? _data;
  Uint8List? _photo;
  String _error = '';
  bool _loading = true;

  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final d = await s.api.detail(s.orgId, widget.ticketId);
      setState(() => _data = d);
      if (flag(obj(d, 'evidence'), 'available') && _photo == null) {
        s.api.photo(s.orgId, widget.ticketId).then((p) {
          if (mounted) setState(() => _photo = p);
        }).catchError((_) {});
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _act(String event, String label) async {
    final t = obj(_data, 'ticket');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Palette.card,
      builder: (_) => _ActionSheet(state: s, ticket: t, event: event, label: label),
    );
    if (saved == true) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved.')));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = obj(_data, 'ticket');
    final ev = obj(_data, 'evidence');
    final events = list(_data, 'events');
    final actions = _data == null ? <(String, String)>[] : actionsFor(t, s.member, flag(_data, 'own'));
    return Scaffold(
      appBar: AppBar(title: Text(str(t, 'ticket_no', 'Complaint')), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh')]),
      body: _data == null
          ? Center(child: _loading ? const CircularProgressIndicator(color: Palette.accent) : Padding(padding: const EdgeInsets.all(24), child: Note(_error, error: true)))
          : RefreshIndicator(
              color: Palette.accent,
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
                Align(alignment: Alignment.centerLeft, child: StatusChip(statusOf(t))),
                const SizedBox(height: 12),
                Text(str(t, 'title'), style: text.headlineMedium),
                const SizedBox(height: 6),
                Row(children: [
                  const Icon(Icons.place_outlined, size: 16, color: Palette.muted),
                  const SizedBox(width: 4),
                  Expanded(child: Text([str(t, 'building'), str(t, 'floor'), str(t, 'room')].where((v) => v.isNotEmpty).join(' · '), style: text.bodyMedium)),
                ]),
                if (_error.isNotEmpty) ...[const SizedBox(height: 12), Note(_error, error: true)],
                const SizedBox(height: 18),
                if (_photo != null)
                  ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(_photo!, height: 230, width: double.infinity, fit: BoxFit.cover))
                else if (flag(ev, 'available'))
                  Container(height: 120, alignment: Alignment.center, decoration: BoxDecoration(color: Palette.sunk, borderRadius: BorderRadius.circular(16)), child: const CircularProgressIndicator(color: Palette.accent)),
                const SizedBox(height: 16),
                _Section(title: 'What happened', children: [
                  Text(str(t, 'description'), style: text.bodyLarge),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _Tag(categoryIcon(str(t, 'category')), str(t, 'category')),
                    if (str(t, 'item').isNotEmpty) _Tag(Icons.label_outline, str(t, 'item')),
                    if (str(t, 'priority').isNotEmpty) _Tag(Icons.flag_outlined, '${str(t, 'priority')} priority'),
                  ]),
                  const SizedBox(height: 12),
                  Text('Reported ${shortDate(num_(t, 'created_at'))}${str(t, 'reporter_name').isNotEmpty ? ' by ${str(t, 'reporter_name')}' : ''}', style: text.bodySmall),
                  if (str(t, 'assignee_name').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Being handled by ${str(t, 'assignee_name')}', style: text.bodyMedium?.copyWith(color: Palette.accent, fontWeight: FontWeight.w600)),
                  ],
                ]),
                const SizedBox(height: 12),
                WhyPriority(state: s, ticket: t, analysis: _data!['analysis'] is Map ? obj(_data, 'analysis') : null),
                if (flag(ev, 'available')) ...[
                  const SizedBox(height: 12),
                  _Section(title: 'Where it was taken', children: [
                    Text('${dbl(ev, 'latitude').toStringAsFixed(5)}, ${dbl(ev, 'longitude').toStringAsFixed(5)}  ·  ±${dbl(ev, 'accuracy').round()} m', style: measured(color: Palette.blue)),
                    const SizedBox(height: 4),
                    Text('Photo received ${shortDate(num_(ev, 'received_at'))}. The floor and room were picked by the person reporting.', style: text.bodySmall),
                  ]),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _Section(title: 'What next?', children: [
                    for (final (event, label) in actions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: event == actions.first.$1 && event != 'comment'
                            ? FilledButton(onPressed: () => _act(event, label), child: Text(label))
                            : OutlinedButton(onPressed: () => _act(event, label), child: Text(label)),
                      ),
                  ]),
                ],
                const SizedBox(height: 12),
                _Section(title: 'History', children: [
                  if (events.isEmpty) Text('Updates are shown to the person who reported it and to staff.', style: text.bodyMedium),
                  for (var i = 0; i < events.length; i++) _EventRow(event: events[i], last: i == events.length - 1),
                ]),
              ]),
            ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 12), ...children]),
        ),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Palette.sunk, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: Palette.ink2), const SizedBox(width: 6), Text(label, style: const TextStyle(fontSize: 13, color: Palette.ink2))]),
      );
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.last});
  final Json event;
  final bool last;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final what = str(event, 'action').replaceAll('_', ' ');
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(width: 12, height: 12, margin: const EdgeInsets.only(top: 4), decoration: BoxDecoration(color: Palette.accent, shape: BoxShape.circle, border: Border.all(color: Palette.accentSoft, width: 3))),
          if (!last) Expanded(child: Container(width: 2, color: Palette.line)),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(what.isEmpty ? 'Update' : what[0].toUpperCase() + what.substring(1), style: text.titleMedium),
              if (str(event, 'note').isNotEmpty) ...[const SizedBox(height: 2), Text(str(event, 'note'), style: text.bodyMedium)],
              const SizedBox(height: 2),
              Text('${str(event, 'actor')} · ${shortDate(num_(event, 'created_at'))}', style: text.bodySmall),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ActionSheet extends StatefulWidget {
  const _ActionSheet({required this.state, required this.ticket, required this.event, required this.label});
  final AppState state;
  final Json ticket;
  final String event, label;
  @override
  State<_ActionSheet> createState() => _ActionSheetState();
}

class _ActionSheetState extends State<_ActionSheet> {
  final _note = TextEditingController();
  String _assignee = '';
  String _duplicate = '';
  late String _priority = str(widget.ticket, 'priority', 'Medium');
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _ready => _note.text.trim().length >= 4 && (widget.event != 'assign' || _assignee.isNotEmpty) && (widget.event != 'duplicate' || _duplicate.isNotEmpty);

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.state.act('ticket_action', {
        'ticketId': str(widget.ticket, 'id'),
        'event': widget.event,
        'note': _note.text.trim(),
        'version': num_(widget.ticket, 'version'),
        'priority': _priority,
        if (_assignee.isNotEmpty) 'assigneeId': _assignee,
        if (_duplicate.isNotEmpty) 'duplicateId': _duplicate,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final s = widget.state;
    final staff = s.members.where((m) {
      final scope = str(m, 'site_scope');
      return flag(m, 'active') &&
          ['admin', 'technician'].contains(str(m, 'role')) &&
          (str(m, 'role') == 'admin' || scope == '*' || scope.split(',').contains(str(t, 'site_id')));
    }).toList();
    final others = s.tickets.where((o) => str(o, 'id') != str(t, 'id') && str(o, 'verification') != 'duplicate').toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.label, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          if (_error.isNotEmpty) ...[Note(_error, error: true), const SizedBox(height: 12)],
          if (widget.event == 'assign') ...[
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(labelText: 'Who should fix it?'),
              items: [for (final m in staff) DropdownMenuItem(value: str(m, 'id'), child: Text(str(m, 'name')))],
              onChanged: (v) => setState(() => _assignee = v ?? ''),
            ),
            const SizedBox(height: 12),
          ],
          if (widget.event == 'duplicate') ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Same as which complaint?'),
              items: [for (final o in others) DropdownMenuItem(value: str(o, 'id'), child: Text('${str(o, 'ticket_no')} · ${str(o, 'title')}', overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _duplicate = v ?? ''),
            ),
            const SizedBox(height: 12),
          ],
          if (widget.event == 'verify') ...[
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'Low', label: Text('Low')), ButtonSegment(value: 'Medium', label: Text('Medium')), ButtonSegment(value: 'High', label: Text('High'))],
              selected: {_priority},
              onSelectionChanged: (v) => setState(() => _priority = v.first),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: widget.event == 'resolve' ? 'What was fixed?' : 'Note', alignLabelWithHint: true),
          ),
          if (widget.event == 'request_reopen')
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Use this only if the same problem came back. A new problem needs a new report.', style: Theme.of(context).textTheme.bodySmall),
            ),
          FilledButton(onPressed: _busy || !_ready ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')),
        ]),
      ),
    );
  }
}
