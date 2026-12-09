import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../theme.dart';
import 'admin.dart';
import 'insights.dart';
import 'report.dart';
import 'rooms.dart';
import 'scan.dart';
import 'ticket.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});
  final AppState state;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _Filter { open, mine, fixed, all }

class _HomeScreenState extends State<HomeScreen> {
  _Filter _filter = _Filter.open;
  String _query = '';

  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    pendingRoom.addListener(_takePendingRoom);
    WidgetsBinding.instance.addPostFrameCallback((_) => _takePendingRoom());
  }

  @override
  void dispose() {
    pendingRoom.removeListener(_takePendingRoom);
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      await s.refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  List<Json> get _visible {
    final q = _query.trim().toLowerCase();
    return s.tickets.where((t) {
      final ok = switch (_filter) {
        _Filter.open => !isDone(t),
        _Filter.mine => flag(t, 'own'),
        _Filter.fixed => ['resolved', 'closed'].contains(str(t, 'status')),
        _Filter.all => true,
      };
      if (!ok) return false;
      if (q.isEmpty) return true;
      return [str(t, 'title'), str(t, 'ticket_no'), str(t, 'building'), str(t, 'room'), str(t, 'category')].any((v) => v.toLowerCase().contains(q));
    }).toList();
  }

  void _open(Json t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicketScreen(state: s, ticketId: str(t, 'id'))));
    _refresh();
  }

  void _report({RoomTour? room}) async {
    final id = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => ReportScreen(state: s, room: room)));
    await _refresh();
    if (id != null && id.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thanks! Your report was sent for checking.')));
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicketScreen(state: s, ticketId: id)));
    }
  }

  /// Scans a room's door QR code, then opens the report form for that room.
  void _scan() async {
    final room = await Navigator.of(context).push<RoomTour>(MaterialPageRoute(builder: (_) => const ScanRoomScreen()));
    if (room != null && mounted) _report(room: room);
  }

  /// A room link that opened the app (or one scanned before sign-in) opens its report form.
  void _takePendingRoom() {
    final room = pendingRoom.value;
    if (room == null || !mounted) return;
    pendingRoom.value = null;
    _report(room: room);
  }

  bool get _canManage => s.role == 'admin' || s.role == 'verifier';

  void _admin() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdminScreen(state: s)));
    _refresh();
  }

  void _profile() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Palette.card,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_displayName.isEmpty ? 'Your account' : _displayName, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(str(s.user, 'email'), style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text('${_roleName(s.role)} · ${str(s.organisation, 'name', 'your organisation')}', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 20),
            if (str(s.organisation, 'emergency_contact').isNotEmpty) ...[
              Note('Urgent? ${str(s.organisation, 'emergency_contact')}', icon: Icons.call_outlined),
              const SizedBox(height: 16),
            ],
            if (_canManage) ...[
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _admin();
                },
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: Text(s.role == 'admin' ? 'Open admin tools' : 'Open verifier tools'),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                s.signOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ]),
        ),
      ),
    );
  }

  void _rooms() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RoomToursScreen()));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final items = _visible;
        final openCount = s.tickets.where((t) => !isDone(t)).length;
        final firstName = _displayName.split(' ').first;
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(onPressed: _report, icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Report a problem')),
          body: SafeArea(
            child: RefreshIndicator(
              color: Palette.accent,
              onRefresh: _refresh,
              child: CustomScrollView(slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
                  sliver: SliverToBoxAdapter(
                    child: Row(children: [
                      const BrandHeader(size: 38),
                      const Spacer(),
                      if (_canManage)
                        TextButton.icon(
                          onPressed: _admin,
                          icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
                          label: Text(s.role == 'admin' ? 'Admin' : 'Verify'),
                        ),
                      const ThemeToggle(),
                      IconButton(onPressed: _rooms, tooltip: '360 view of the demo rooms', icon: Icon(Icons.threesixty, color: Palette.accent)),
                      IconButton(onPressed: _profile, tooltip: 'Your account', icon: CircleAvatar(backgroundColor: Palette.accentSoft, child: _displayName.isEmpty ? Icon(Icons.person_outline, color: Palette.accent) : Text(_initials(), style: TextStyle(color: Palette.accent, fontWeight: FontWeight.w700)))),
                    ]),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Eyebrow('Your campus complaints'),
                      const SizedBox(height: 12),
                      Text(firstName.isEmpty ? 'Hello' : 'Hi $firstName', style: text.headlineMedium),
                      const SizedBox(height: 4),
                      Text(openCount == 0 ? 'Nothing waiting right now. Nice.' : '$openCount ${openCount == 1 ? 'problem is' : 'problems are'} still being worked on.', style: text.bodyMedium),
                      const SizedBox(height: 14),
                      _ScanCard(onTap: _scan),
                      const SizedBox(height: 10),
                      _RoomsCard(onTap: _rooms),
                      const SizedBox(height: 14),
                      TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: const InputDecoration(hintText: 'Search by room, item or number', prefixIcon: Icon(Icons.search), isDense: true),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (final (f, label) in [(_Filter.open, 'Open'), (_Filter.mine, 'Mine'), (_Filter.fixed, 'Fixed'), (_Filter.all, 'All')])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: _filter == f,
                                onSelected: (_) => setState(() => _filter = f),
                                selectedColor: Palette.ink,
                                labelStyle: TextStyle(color: _filter == f ? Palette.paper : Palette.ink2, fontWeight: FontWeight.w600),
                                backgroundColor: Palette.card,
                                side: BorderSide(color: Palette.line),
                                showCheckmark: false,
                                shape: const StadiumBorder(),
                              ),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                ),
                if (items.isEmpty)
                  SliverToBoxAdapter(
                    child: EmptyView(
                      icon: _filter == _Filter.fixed ? Icons.handyman_outlined : Icons.check_circle_outline,
                      title: _query.isNotEmpty ? 'No matches' : (_filter == _Filter.mine ? "You haven't reported anything yet" : 'All clear here'),
                      body: _query.isNotEmpty ? 'Try a different word.' : 'If you see a broken fan, a leaking tap or a dead projector, tap "Report a problem".',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                    sliver: SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _TicketCard(ticket: items[i], onTap: () => _open(items[i])),
                    ),
                  ),
              ]),
            ),
          ),
        );
      },
    );
  }

  /// The person's name, or nothing when only their email is known.
  String get _displayName {
    final name = str(s.member, 'name', str(s.user, 'name')).trim();
    return name.contains('@') ? '' : name;
  }

  String _initials() {
    final name = str(s.member, 'name', str(s.user, 'email', '?')).trim();
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }
}

/// Opens the camera to scan the QR code at a room's door.
class _ScanCard extends StatelessWidget {
  const _ScanCard({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Palette.line)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Icon(Icons.qr_code_scanner, color: Palette.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Scan a room’s QR code', style: TextStyle(fontWeight: FontWeight.w700, color: Palette.ink)),
                const SizedBox(height: 2),
                Text('At the classroom or lab door. The room is filled in for you.', style: TextStyle(fontSize: 12.5, color: Palette.muted)),
              ]),
            ),
            Icon(Icons.chevron_right, color: Palette.accent),
          ]),
        ),
      ),
    );
  }
}

/// Opens the 360° views of the classroom and lab used in the demo.
class _RoomsCard extends StatelessWidget {
  const _RoomsCard({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Palette.accentSoft,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Icon(Icons.threesixty, color: Palette.accent),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Look around in 360°', style: TextStyle(fontWeight: FontWeight.w700, color: Palette.ink)),
                SizedBox(height: 2),
                Text('Classroom BSN-CR-303 and the Charles Babbage Lab', style: TextStyle(fontSize: 12.5, color: Palette.muted)),
              ]),
            ),
            Icon(Icons.chevron_right, color: Palette.accent),
          ]),
        ),
      ),
    );
  }
}

String _roleName(String role) => const {'admin': 'Admin', 'verifier': 'Verifier', 'technician': 'Maintenance staff', 'reporter': 'Student'}[role] ?? 'Member';

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.onTap});
  final Json ticket;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Palette.sunk, borderRadius: BorderRadius.circular(12)),
              child: Icon(categoryIcon(str(t, 'category')), color: Palette.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(str(t, 'title'), style: text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text([str(t, 'building'), str(t, 'room')].where((v) => v.isNotEmpty).join(' · '), style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 10),
                Row(children: [
                  StatusChip(statusOf(t)),
                  if (str(t, 'priority_band').isNotEmpty) ...[const SizedBox(width: 6), PriorityBadge(score: num_(t, 'priority_score'), band: str(t, 'priority_band'))],
                  const Spacer(),
                  Text(timeAgo(num_(t, 'created_at')), style: text.bodySmall),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
