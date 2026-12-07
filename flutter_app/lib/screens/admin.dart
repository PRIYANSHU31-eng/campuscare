import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../theme.dart';
import 'insights.dart';
import 'ticket.dart';

const roleNames = {'admin': 'Admin', 'verifier': 'Verifier', 'technician': 'Maintenance staff', 'reporter': 'Student'};

/// The admin tools from the website, for admins and verifiers. Everything goes through the same API.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final admin = state.role == 'admin';
    final tabs = <(String, Widget)>[
      ('Overview', _Overview(state: state)),
      ('To check', _Queue(state: state)),
      ('Insights', InsightsTab(state: state)),
      if (admin) ...[
        ('People', _People(state: state)),
        ('Students', _Students(state: state)),
        ('Places', _Places(state: state)),
        ('Settings', _Settings(state: state)),
      ],
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(admin ? 'Admin tools' : 'Verifier tools'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Palette.ink,
            unselectedLabelColor: Palette.muted,
            indicatorColor: Palette.bmsBlue,
            tabs: [for (final t in tabs) Tab(text: t.$1)],
          ),
        ),
        body: TabBarView(children: [for (final t in tabs) t.$2]),
      ),
    );
  }
}

// ---------- Shared bits ----------

Future<void> _run(BuildContext context, Future<void> Function() job, String done) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await job();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

Future<void> _refresh(BuildContext context, AppState s) async {
  try {
    await s.refresh();
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

class _Spec {
  const _Spec(this.key, this.label, {this.initial = '', this.options, this.number = false, this.hint});
  final String key;
  final String label;
  final String initial;
  final Map<String, String>? options;
  final bool number;
  final String? hint;
}

Future<Map<String, String>?> _ask(BuildContext context, String title, List<_Spec> specs, {String save = 'Save', String? note}) =>
    showDialog<Map<String, String>>(context: context, builder: (_) => _FormDialog(title: title, specs: specs, save: save, note: note));

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.specs, required this.save, this.note});
  final String title;
  final List<_Spec> specs;
  final String save;
  final String? note;
  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  late final Map<String, TextEditingController> _text = {
    for (final s in widget.specs)
      if (s.options == null) s.key: TextEditingController(text: s.initial),
  };
  late final Map<String, String> _picked = {
    for (final s in widget.specs)
      if (s.options != null) s.key: s.options!.containsKey(s.initial) ? s.initial : s.options!.keys.first,
  };

  bool get _ready => widget.specs.every((s) => s.options != null || _text[s.key]!.text.trim().isNotEmpty);

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Palette.card,
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.note != null) ...[Text(widget.note!, style: Theme.of(context).textTheme.bodySmall), const SizedBox(height: 12)],
          for (final s in widget.specs) ...[
            if (s.options != null)
              DropdownButtonFormField<String>(
                initialValue: _picked[s.key],
                isExpanded: true,
                decoration: InputDecoration(labelText: s.label),
                items: [for (final e in s.options!.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _picked[s.key] = v ?? _picked[s.key]!),
              )
            else
              TextField(
                controller: _text[s.key],
                keyboardType: s.number ? TextInputType.number : TextInputType.text,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: s.label, hintText: s.hint),
              ),
            const SizedBox(height: 12),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _ready ? () => Navigator.pop(context, {..._picked, for (final e in _text.entries) e.key: e.value.text.trim()}) : null,
          child: Text(widget.save),
        ),
      ],
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.eyebrow, this.title, {this.action});
  final String eyebrow;
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Eyebrow(eyebrow),
              const SizedBox(height: 10),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
            ]),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ]),
      );
}

class _Box extends StatelessWidget {
  const _Box({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(margin: const EdgeInsets.only(bottom: 10), child: child);
}

class _TicketTile extends StatelessWidget {
  const _TicketTile({required this.state, required this.ticket});
  final AppState state;
  final Json ticket;
  @override
  Widget build(BuildContext context) {
    final t = ticket;
    return _Box(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        leading: Icon(categoryIcon(str(t, 'category')), color: Palette.accent),
        title: Text(str(t, 'title'), maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text([str(t, 'ticket_no'), str(t, 'building'), str(t, 'room')].where((v) => v.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            Row(children: [
              StatusChip(statusOf(t)),
              if (str(t, 'priority_band').isNotEmpty) ...[const SizedBox(width: 6), PriorityBadge(score: num_(t, 'priority_score'), band: str(t, 'priority_band'))],
              const Spacer(),
              Text(timeAgo(num_(t, 'created_at'))),
            ]),
          ]),
        ),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicketScreen(state: state, ticketId: str(t, 'id'))));
          if (context.mounted) _refresh(context, state);
        },
      ),
    );
  }
}

// ---------- Overview ----------

class _Overview extends StatelessWidget {
  const _Overview({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final all = state.tickets;
          final open = all.where((t) => !isDone(t)).toList();
          final hours = num_(state.organisation, 'response_hours');
          final limit = (hours == 0 ? 24 : hours) * 3600000;
          final now = DateTime.now().millisecondsSinceEpoch;
          int count(bool Function(Json) f) => all.where(f).length;
          final stats = [
            ('Open', open.length, Palette.bmsBlue),
            ('To check', count((t) => ['pending', 'needs_info'].contains(str(t, 'verification')) || str(t, 'reopen') == 'pending'), Palette.amber),
            ('Not assigned', count((t) => str(t, 'verification') == 'verified' && str(t, 'status') == 'awaiting_assignment'), Palette.red),
            ('Being fixed', open.where((t) => ['assigned', 'in_progress', 'on_hold'].contains(str(t, 'status'))).length, Palette.blue),
            ('Late', open.where((t) => now - num_(t, 'created_at') > limit).length, Palette.red),
            ('Fixed', count((t) => ['resolved', 'closed'].contains(str(t, 'status'))), Palette.green),
          ];
          Map<String, int> tally(String key) {
            final m = <String, int>{};
            for (final t in open) {
              final k = str(t, key, 'Other');
              m[k.isEmpty ? 'Other' : k] = (m[k.isEmpty ? 'Other' : k] ?? 0) + 1;
            }
            return Map.fromEntries(m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
          }

          final text = Theme.of(context).textTheme;
          return RefreshIndicator(
            onRefresh: () => _refresh(context, state),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
              _Head('${str(state.organisation, 'name', 'Your campus')} at a glance', 'Complaints right now'),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.9,
                children: [
                  for (final (label, n, color) in stats)
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text(label, style: text.bodySmall),
                          Text('$n', style: text.headlineMedium?.copyWith(fontSize: 28, color: n == 0 ? Palette.muted : color)),
                        ]),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text('Late means open for longer than the ${hours == 0 ? 24 : hours}-hour response time in Settings.', style: text.bodySmall),
              const SizedBox(height: 24),
              _Bars('Open problems by type', tally('category')),
              _Bars('Busiest buildings', tally('building')),
              const SizedBox(height: 8),
              Text('${state.members.length} people · ${state.sites.length} sites · ${list(state.workspace, 'buildings').length} buildings · ${state.locations.length} rooms', style: text.bodySmall),
            ]),
          );
        },
      );
}

class _Bars extends StatelessWidget {
  const _Bars(this.title, this.values);
  final String title;
  final Map<String, int> values;
  @override
  Widget build(BuildContext context) {
    final top = values.values.fold<int>(0, (a, b) => b > a ? b : a);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Eyebrow(title, rule: false),
        const SizedBox(height: 12),
        if (values.isEmpty) Text('Nothing open.', style: Theme.of(context).textTheme.bodySmall),
        for (final e in values.entries.take(6))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              SizedBox(width: 130, child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis)),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: top == 0 ? 0 : e.value / top, minHeight: 10, color: Palette.bmsBlue, backgroundColor: Palette.sunk),
                ),
              ),
              SizedBox(width: 36, child: Text('${e.value}', textAlign: TextAlign.right, style: measured())),
            ]),
          ),
      ]),
    );
  }
}

// ---------- To check ----------

class _Queue extends StatelessWidget {
  const _Queue({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final check = state.tickets.where((t) => ['pending', 'needs_info'].contains(str(t, 'verification')) || str(t, 'reopen') == 'pending').toList();
          final assign = state.tickets.where((t) => str(t, 'verification') == 'verified' && str(t, 'status') == 'awaiting_assignment').toList();
          return RefreshIndicator(
            onRefresh: () => _refresh(context, state),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
              _Head('Verification', check.isEmpty ? 'Nothing to check' : '${check.length} waiting for a check'),
              if (check.isEmpty)
                const Note('New reports and reopening requests show up here. Open one to verify it, ask for details or link it as a duplicate.')
              else
                for (final t in check) _TicketTile(state: state, ticket: t),
              if (state.role == 'admin') ...[
                const SizedBox(height: 20),
                _Head('Assignment', assign.isEmpty ? 'Everyone has a job' : '${assign.length} verified, not assigned'),
                if (assign.isEmpty)
                  const Note('Verified problems that still need someone to fix them show up here.')
                else
                  for (final t in assign) _TicketTile(state: state, ticket: t),
              ],
            ]),
          );
        },
      );
}

// ---------- People ----------

class _People extends StatelessWidget {
  const _People({required this.state});
  final AppState state;

  Future<void> _add(BuildContext context) async {
    final v = await _ask(context, 'Add a person', const [
      _Spec('name', 'Full name'),
      _Spec('email', 'College email', hint: 'name@bmsit.in'),
      _Spec('role', 'Role', initial: 'technician', options: roleNames),
    ], save: 'Add', note: 'They can sign in with this email straight away. Only @bmsit.in and @bmsit.ac.in addresses work during the pilot.');
    if (v == null || !context.mounted) return;
    await _run(context, () async {
      await state.act('invite_member', {'name': v['name'], 'email': v['email'], 'role': v['role'], 'site_scope': '*'});
      await state.refresh();
    }, '${v['name']} was added.');
  }

  Future<void> _deactivate(BuildContext context, Json m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.card,
        title: Text('Remove ${str(m, 'name')}?'),
        content: const Text('They will no longer be able to sign in. Their past reports and comments stay, and you can switch them back on later with Change access.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove access')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, () async {
      await state.act('deactivate_member', {'memberId': str(m, 'id')});
      await state.refresh();
    }, '${str(m, 'name')} can no longer sign in.');
  }

  Future<void> _change(BuildContext context, Json m) async {
    final name = str(m, 'name').contains('@') ? str(m, 'email') : str(m, 'name', str(m, 'email'));
    final v = await _ask(context, 'Change access', [
      _Spec('role', 'Role', initial: str(m, 'role'), options: roleNames),
      _Spec('active', 'Can sign in', initial: flag(m, 'active') ? 'yes' : 'no', options: const {'yes': 'Yes', 'no': 'No, remove access'}),
    ], note: '$name\n${str(m, 'email')}');
    if (v == null || !context.mounted) return;
    await _run(context, () async {
      try {
        await state.act('update_member', {'memberId': str(m, 'id'), 'role': v['role'], 'site_scope': str(m, 'site_scope', '*'), 'active': v['active'] == 'yes'});
      } on ApiException catch (e) {
        // The live server only understands this once Rohit deploys the update.
        if (e.message == 'Unknown action.') throw ApiException(e.status, 'The server does not support changing access yet. It needs the latest CampusCare update.');
        rethrow;
      }
      await state.refresh();
    }, 'Access updated for $name.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final people = state.members;
          final me = str(state.member, 'id');
          final active = people.where((m) => flag(m, 'active')).length;
          return RefreshIndicator(
            onRefresh: () => _refresh(context, state),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
              _Head('People', '$active active', action: FilledButton.icon(onPressed: () => _add(context), style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 16)), icon: const Icon(Icons.person_add_alt), label: const Text('Add'))),
              for (final m in people)
                _Box(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: flag(m, 'active') ? Palette.accentSoft : Palette.sunk,
                      child: str(m, 'name').isEmpty || str(m, 'name').contains('@')
                          ? Icon(Icons.person_outline, color: flag(m, 'active') ? Palette.accent : Palette.muted)
                          : Text(_initials(str(m, 'name')), style: TextStyle(color: flag(m, 'active') ? Palette.accent : Palette.muted, fontWeight: FontWeight.w700)),
                    ),
                    title: Text((str(m, 'name').contains('@') ? 'No name yet' : str(m, 'name', 'No name yet')) + (str(m, 'id') == me ? ' (you)' : '')),
                    subtitle: Text('${roleNames[str(m, 'role')] ?? str(m, 'role')} · ${str(m, 'email')}${flag(m, 'active') ? '' : ' · no access'}', maxLines: 2),
                    onTap: str(m, 'id') == me ? null : () => _change(context, m),
                    trailing: str(m, 'id') == me
                        ? null
                        : Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(tooltip: 'Change access', icon: const Icon(Icons.manage_accounts_outlined), onPressed: () => _change(context, m)),
                            if (flag(m, 'active')) IconButton(tooltip: 'Remove access', icon: const Icon(Icons.person_off_outlined), onPressed: () => _deactivate(context, m)),
                          ]),
                  ),
                ),
            ]),
          );
        },
      );
}

String _initials(String name) {
  final parts = name.split(RegExp(r'[\s@.]+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return (parts.first[0] + (parts.length > 1 && !name.contains('@') ? parts.last[0] : '')).toUpperCase();
}

// ---------- Students ----------

class _Students extends StatefulWidget {
  const _Students({required this.state});
  final AppState state;
  @override
  State<_Students> createState() => _StudentsState();
}

class _StudentsState extends State<_Students> with AutomaticKeepAliveClientMixin {
  Json _data = {};
  bool _loading = true;
  String _error = '';
  String _search = '';
  int _page = 1;

  @override
  bool get wantKeepAlive => true;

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
      final d = await widget.state.api.students(page: _page, search: _search);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Json> get _cohorts => list(_data, 'cohorts');

  void _go(int page) {
    _page = page;
    _load();
  }

  Future<void> _addBatch() async {
    final year = DateTime.now().year;
    final v = await _ask(context, 'Add a batch', [
      _Spec('name', 'Batch name', hint: 'e.g. 2024 admissions'),
      _Spec('year', 'Year of admission', initial: '$year', number: true),
      const _Spec('years', 'Years of access', initial: '4', number: true),
    ], save: 'Add batch', note: 'Students in an active batch can sign in from 1 August of the admission year until the end of their access.');
    if (v == null || !mounted) return;
    final y = int.tryParse(v['year']!) ?? year, n = int.tryParse(v['years']!) ?? 4;
    await _run(context, () async {
      await widget.state.api.rosterAction('save_cohort', {
        'name': v['name'],
        'admissionYear': y,
        'startsAt': DateTime(y, 8, 1).millisecondsSinceEpoch,
        'endsAt': DateTime(y + n, 8, 31).millisecondsSinceEpoch,
        'active': true,
      });
      await _load();
    }, 'Batch ${v['name']} was added.');
  }

  Future<void> _addStudent() async {
    if (_cohorts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a batch first.')));
      return;
    }
    final v = await _ask(context, 'Add a student', [
      const _Spec('name', 'Full name'),
      const _Spec('usn', 'USN', hint: '1BY24CS001'),
      const _Spec('email', 'College email', hint: 'name@bmsit.in'),
      _Spec('cohortId', 'Batch', options: {for (final c in _cohorts) str(c, 'id'): str(c, 'name')}),
      const _Spec('status', 'Status', initial: 'active', options: {'active': 'Studying', 'graduated': 'Graduated', 'withdrawn': 'Left', 'suspended': 'Suspended'}),
    ], save: 'Save student');
    if (v == null || !mounted) return;
    await _run(context, () async {
      await widget.state.api.rosterAction('save_student', v);
      await _load();
    }, '${v['name']} was saved.');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final students = list(_data, 'students');
    final pages = obj(_data, 'pagination');
    final total = num_(pages, 'total'), totalPages = num_(pages, 'totalPages');
    final text = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        _Head('Students', _loading && _data.isEmpty ? 'Loading…' : '$total on the list'),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _addBatch, icon: const Icon(Icons.group_add_outlined), label: const Text('Add batch'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton.icon(onPressed: _addStudent, icon: const Icon(Icons.person_add_alt), label: const Text('Add student'))),
        ]),
        const SizedBox(height: 16),
        if (_error.isNotEmpty) ...[Note(_error, error: true), const SizedBox(height: 12)],
        if (_cohorts.isNotEmpty) ...[
          const Eyebrow('Batches', rule: false),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in _cohorts)
              Chip(
                avatar: Icon(flag(c, 'active') ? Icons.check_circle : Icons.pause_circle_outline, size: 16, color: flag(c, 'active') ? Palette.green : Palette.muted),
                label: Text('${str(c, 'name')} · ${num_(c, 'admission_year')}'),
                backgroundColor: Palette.card,
                side: const BorderSide(color: Palette.line),
              ),
          ]),
          const SizedBox(height: 20),
        ],
        TextField(
          decoration: const InputDecoration(hintText: 'Search by name, USN or email', prefixIcon: Icon(Icons.search), isDense: true),
          textInputAction: TextInputAction.search,
          onSubmitted: (v) {
            _search = v.trim();
            _page = 1;
            _load();
          },
        ),
        const SizedBox(height: 12),
        if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        if (!_loading && students.isEmpty)
          Note(_search.isEmpty ? 'No students yet. Add a batch, then add students one by one, or import a whole list on the website.' : 'No student matches "$_search".'),
        if (!_loading)
          for (final st in students)
            _Box(
              child: ListTile(
                title: Text(str(st, 'name')),
                subtitle: Text('${str(st, 'usn')} · ${str(st, 'email')}\n${str(st, 'cohort_name')}', maxLines: 3),
                isThreeLine: true,
                trailing: StatusChip(const {'active': 'Studying', 'graduated': 'Graduated', 'withdrawn': 'Left', 'suspended': 'Suspended'}[str(st, 'status')] ?? str(st, 'status')),
              ),
            ),
        if (totalPages > 1)
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(onPressed: _page > 1 ? () => _go(_page - 1) : null, child: const Text('Previous')),
            Text('Page $_page of $totalPages', style: text.bodySmall),
            TextButton(onPressed: _page < totalPages ? () => _go(_page + 1) : null, child: const Text('Next')),
          ]),
      ]),
    );
  }
}

// ---------- Places ----------

class _Places extends StatelessWidget {
  const _Places({required this.state});
  final AppState state;

  Future<void> _addRoom(BuildContext context, List<Json> buildings) async {
    if (buildings.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a building on the website first. It needs a map position.')));
      return;
    }
    final v = await _ask(context, 'Add a room', [
      _Spec('buildingId', 'Building', options: {for (final b in buildings) str(b, 'id'): str(b, 'name')}),
      const _Spec('floor', 'Floor', hint: 'Ground, 1st, 2nd…'),
      const _Spec('name', 'Room or area', hint: 'e.g. CSE Lab 2'),
      const _Spec('private', 'Who can see complaints here', initial: 'no', options: {'no': 'Everyone on campus', 'yes': 'Only the reporter and staff'}),
    ], save: 'Add room');
    if (v == null || !context.mounted) return;
    await _run(context, () async {
      await state.act('add_location', {'buildingId': v['buildingId'], 'floor': v['floor'], 'name': v['name'], 'private': v['private'] == 'yes'});
      await state.refresh();
    }, '${v['name']} was added.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final buildings = list(state.workspace, 'buildings');
          final text = Theme.of(context).textTheme;
          return RefreshIndicator(
            onRefresh: () => _refresh(context, state),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
              _Head('Places', '${buildings.length} buildings, ${state.locations.length} rooms',
                  action: FilledButton.icon(onPressed: () => _addRoom(context, buildings), style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 16)), icon: const Icon(Icons.add_location_alt_outlined), label: const Text('Room'))),
              if (state.sites.isEmpty) const Note('No sites yet. Sites and buildings need map positions, so add them on the website.'),
              for (final site in state.sites) ...[
                Row(children: [
                  Icon(Icons.location_city, size: 18, color: flag(site, 'enabled') ? Palette.bmsBlue : Palette.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(str(site, 'name'), style: text.titleMedium)),
                  Text('${num_(site, 'radius')} m', style: measured(size: 12, color: Palette.muted)),
                ]),
                const SizedBox(height: 10),
                for (final b in buildings.where((b) => str(b, 'site_id') == str(site, 'id')))
                  _Box(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(str(b, 'name'), style: text.titleSmall),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final l in state.locations.where((l) => str(l, 'building_id') == str(b, 'id')))
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: flag(l, 'private') ? const Icon(Icons.lock_outline, size: 14) : null,
                              label: Text([str(l, 'floor'), str(l, 'name')].where((v) => v.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 12.5)),
                              backgroundColor: Palette.paper,
                              side: const BorderSide(color: Palette.line),
                            ),
                          if (!state.locations.any((l) => str(l, 'building_id') == str(b, 'id'))) Text('No rooms yet', style: text.bodySmall),
                        ]),
                      ]),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
            ]),
          );
        },
      );
}

// ---------- Settings ----------

class _Settings extends StatefulWidget {
  const _Settings({required this.state});
  final AppState state;
  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  Json get org => widget.state.organisation;
  late final _hours = TextEditingController(text: '${num_(org, 'response_hours')}');
  late final _accuracy = TextEditingController(text: '${num_(org, 'max_accuracy')}');
  late final _contact = TextEditingController(text: str(org, 'emergency_contact'));
  late final _label = TextEditingController(text: str(org, 'identifier_label'));
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_hours, _accuracy, _contact, _label]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    await _run(context, () async {
      await widget.state.act('save_settings', {
        'name': str(org, 'name'),
        'color': str(org, 'color', '#3A74B8'),
        'response_hours': num.tryParse(_hours.text.trim()) ?? 24,
        'max_accuracy': num.tryParse(_accuracy.text.trim()) ?? 50,
        'emergency_contact': _contact.text.trim(),
        'identifier_label': _label.text.trim(),
      });
      await widget.state.connect();
    }, 'Settings saved.');
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        _Head('Settings', str(org, 'name', 'Your organisation')),
        TextField(controller: _hours, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Response time in hours', helperText: 'Open complaints older than this count as late (1 to 720).')),
        const SizedBox(height: 16),
        TextField(controller: _accuracy, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Location accuracy needed, in metres', helperText: 'Reports from a phone less accurate than this are refused (5 to 100).')),
        const SizedBox(height: 16),
        TextField(controller: _contact, decoration: const InputDecoration(labelText: 'Urgent contact', helperText: 'Shown to everyone for emergencies.')),
        const SizedBox(height: 16),
        TextField(controller: _label, decoration: const InputDecoration(labelText: 'ID label', helperText: 'What your organisation calls its ID, such as USN.')),
        const SizedBox(height: 24),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save settings')),
        const SizedBox(height: 16),
        const Note('Sites and buildings need map positions, and student lists can be imported from a spreadsheet. Do those on the website.'),
      ]);
}
