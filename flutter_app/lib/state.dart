import 'package:flutter/foundation.dart';

import 'api.dart';

const categories = ['Electrical', 'Plumbing', 'Furniture', 'Classroom technology', 'Drinking water', 'Appliances', 'Lifts', 'Gym equipment', 'Other'];

/// What the app knows about the signed-in person and their workspace.
class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onAccessLost = (e) {
      if (signedIn) {
        _clear();
        error = e.message;
        notifyListeners();
      }
    };
  }
  final Api api;

  bool starting = true;
  bool signedIn = false;
  String error = '';
  Json bootstrap = {};
  Json workspace = {};
  String orgId = '';

  Json get user => obj(bootstrap, 'user');
  Json get member => obj(workspace, 'member');
  String get role => str(member, 'role');
  Json get organisation => list(bootstrap, 'organisations').firstWhere((o) => str(o, 'id') == orgId, orElse: () => {});
  List<Json> get tickets => list(workspace, 'tickets');
  List<Json> get sites => list(workspace, 'sites');
  List<Json> get locations => list(workspace, 'locations');
  List<Json> get members => list(workspace, 'members');
  bool get isStaff => role == 'admin' || role == 'verifier' || role == 'technician';

  void _clear() {
    signedIn = false;
    bootstrap = {};
    workspace = {};
    orgId = '';
  }

  /// On launch: reuse a saved session if the server still accepts it.
  Future<void> start() async {
    try {
      final status = await api.accessStatus();
      if (flag(status, 'verified')) await connect();
    } catch (_) {
      // Stay on the sign-in screen.
    } finally {
      starting = false;
      notifyListeners();
    }
  }

  Future<void> connect() async {
    await api.action('initialise', {'demo': false});
    final boot = await api.bootstrap();
    final orgs = list(boot, 'organisations');
    if (orgs.isEmpty) throw ApiException(403, 'Your BMSIT workspace is not available yet. Ask the admin to add you.');
    final id = orgs.firstWhere((o) => str(o, 'id') == orgId, orElse: () => orgs.first);
    final ws = await api.workspace(str(id, 'id'));
    final bound = obj(ws, 'accessIdentity');
    final who = obj(boot, 'user');
    if (str(bound, 'id') != str(who, 'id')) {
      _clear();
      throw ApiException(401, 'Your account changed. Please sign in again.', signInRequired: true);
    }
    bootstrap = boot;
    orgId = str(id, 'id');
    workspace = ws;
    signedIn = true;
    error = '';
    notifyListeners();
  }

  Future<void> refresh() async {
    if (orgId.isEmpty) return;
    final ws = await api.workspace(orgId);
    if (str(obj(ws, 'accessIdentity'), 'id') != str(user, 'id')) {
      _clear();
      notifyListeners();
      throw ApiException(401, 'Your account changed. Please sign in again.', signInRequired: true);
    }
    workspace = ws;
    notifyListeners();
  }

  Future<Json> act(String name, Json values) => api.action(name, {...values, 'orgId': orgId});

  Future<void> signOut() async {
    try {
      await api.signOut();
    } catch (_) {
      // Local state is cleared either way.
    }
    _clear();
    notifyListeners();
  }
}

String statusOf(Json t) {
  if (str(t, 'reopen') == 'pending') return 'Reopening requested';
  switch (str(t, 'verification')) {
    case 'pending':
      return 'Pending verification';
    case 'needs_info':
      return 'Needs information';
    case 'not_confirmed':
      return 'Not confirmed';
    case 'duplicate':
      return 'Duplicate';
  }
  return const {
        'awaiting_assignment': 'Awaiting assignment',
        'assigned': 'Assigned',
        'in_progress': 'In progress',
        'on_hold': 'On hold',
        'resolved': 'Resolved',
        'closed': 'Closed',
      }[str(t, 'status')] ??
      'Submitted';
}

bool isDone(Json t) => ['resolved', 'closed'].contains(str(t, 'status')) || str(t, 'verification') == 'duplicate' || str(t, 'verification') == 'not_confirmed';

/// Which buttons to show. The server still decides what is allowed; this only hides what can't work.
List<(String, String)> actionsFor(Json t, Json member, bool own) {
  final role = str(member, 'role');
  final admin = role == 'admin';
  final reviewer = admin || role == 'verifier';
  final worker = admin || (role == 'technician' && str(t, 'assignee_id') == str(member, 'id'));
  final verified = str(t, 'verification') == 'verified';
  final status = str(t, 'status');
  final reopen = str(t, 'reopen') == 'pending';
  return [
    if (reviewer && ['pending', 'needs_info'].contains(str(t, 'verification'))) ...[
      ('verify', 'Verify issue'),
      ('needs_info', 'Ask for more information'),
      ('not_confirmed', 'Mark not confirmed'),
      ('duplicate', 'Link as duplicate'),
    ],
    if (admin && verified && ['awaiting_assignment', 'assigned', 'on_hold'].contains(status)) ('assign', 'Assign someone'),
    if (worker && verified && ['assigned', 'on_hold'].contains(status)) ('start', status == 'on_hold' ? 'Resume repair' : 'Start repair'),
    if (worker && ['assigned', 'in_progress'].contains(status)) ('hold', 'Put on hold'),
    if (worker && verified && ['assigned', 'in_progress', 'on_hold'].contains(status)) ('resolve', 'Mark as fixed'),
    if ((own || admin) && status == 'resolved' && !reopen) ('close', 'Yes, it is fixed'),
    if (own && ['resolved', 'closed'].contains(status) && !reopen) ('request_reopen', 'It is still broken'),
    if (reviewer && reopen) ...[('approve_reopen', 'Accept reopening'), ('decline_reopen', 'Decline reopening')],
    if (own && ['needs_info', 'not_confirmed'].contains(str(t, 'verification'))) ('clarify', 'Add the missing details'),
    if (own || reviewer || worker) ('comment', 'Add a comment'),
  ];
}
