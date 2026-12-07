import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../algorithms.dart';
import '../api.dart';
import '../state.dart';
import '../theme.dart';
import 'ticket.dart';

/// What each algorithm does, in plain words, for the "How it works" sheets.
const howItWorks = <String, (String, String)>{
  'priority': (
    'Explainable priority score',
    'Each complaint gets a score from 0 to 100: P = 100 · Σ wᵢ·fᵢ / Σ wᵢ. The factors are category severity (25%), '
        'safety words such as "spark" or "leak" (20%), how many others are affected (15%), how long it has waited '
        'against the review target (15%), the priority staff gave it (15%) and the reporter\'s track record (10%). '
        'Bands: 75+ Critical, 55+ High, 35+ Medium, else Low. Every factor is shown, so the score is never a black box.'
  ),
  'assign': (
    'Hungarian algorithm (optimal assignment)',
    'Jobs waiting for a technician are matched to staff by the Kuhn–Munkres (Hungarian) algorithm, which finds the '
        'assignment with the lowest total cost in O(n³). Cost = 0.6 × current workload + 0.4 × (1 − skill), where skill is '
        'the share of that category the person has fixed before. Each person takes at most 3 new jobs, and nobody is '
        'given a site they do not cover.'
  ),
  'duplicates': (
    'Duplicate detection (TF-IDF + place + time)',
    'Two reports are compared on wording (TF-IDF vectors and cosine similarity), distance between where the photos '
        'were taken (haversine, within 25 m) and time (within 10 days). A near-identical photo adds a boost and a '
        'different category lowers it. Pairs scoring 35% or more are flagged for a person to check.'
  ),
  'photos': (
    'Perceptual photo hash (dHash)',
    'Every photo is shrunk to 9×8 grey pixels and turned into a 64-bit fingerprint by comparing neighbouring pixels. '
        'Two photos whose fingerprints differ in 6 bits or fewer (Hamming distance) are almost certainly the same '
        'picture, even after resizing or re-saving. This catches one photo reused for several complaints.'
  ),
  'hotspots': (
    'ST-DBSCAN hotspots',
    'Spatio-temporal DBSCAN (Birant & Kut, 2007) groups complaints that are close in both place (15 m) and time '
        '(7 days). Four or more together form a hotspot: a sign of a deeper fault, such as a whole floor\'s wiring, '
        'rather than separate one-off problems.'
  ),
  'reporters': (
    'Beta reputation (reporter credibility)',
    'A reporter\'s reliability is the mean of a Beta(α, β) distribution, with α = 1 + reports staff verified and '
        'β = 1 + reports staff could not confirm (Jøsang & Ismail, 2002). New reporters start at 50%. The 95% range '
        'shows how sure the estimate is. It only nudges priority (10%); it never blocks anyone from reporting.'
  ),
  'trend': (
    'Weekly trend',
    'Complaints reported and fixed in each of the last 8 weeks. If the blue bars stay above the green ones, '
        'the backlog is growing.'
  ),
  'classifier': (
    'Naive Bayes category classifier',
    'A multinomial Naive Bayes model with Laplace smoothing. It reads each word and also its 3- and 4-letter chunks, '
        'so typos like "projecter" still match "projector". It is trained on about 1,400 campus-style complaints '
        '(including Hindi, Kannada and Telugu words typed in English letters), a word list for each category and '
        'every complaint staff have verified. It works out P(category | words) and shows the words that decided it. '
        'The report form uses it to suggest the category as you type, on the phone, with no internet needed.'
  ),
};

void showHowItWorks(BuildContext context, String key) {
  final (title, body) = howItWorks[key]!;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    backgroundColor: Palette.card,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Eyebrow('How it works'),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Text(body, style: Theme.of(context).textTheme.bodyLarge),
        ]),
      ),
    ),
  );
}

Color bandColor(String band) => switch (band) {
      'Critical' => Palette.red,
      'High' => Palette.cta,
      'Medium' => Palette.amber,
      _ => Palette.green,
    };

Color bandSoft(String band) => switch (band) {
      'Critical' || 'High' => Palette.redSoft,
      'Medium' => Palette.amberSoft,
      _ => Palette.greenSoft,
    };

/// The score and band the server gave a complaint.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge({super.key, required this.score, required this.band});
  final int score;
  final String band;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bandSoft(band), borderRadius: BorderRadius.circular(99)),
        child: Text('$score · $band', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: bandColor(band))),
      );
}

class _InfoButton extends StatelessWidget {
  const _InfoButton(this.topic);
  final String topic;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'How it works',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.info_outline, color: Palette.accent, size: 20),
        onPressed: () => showHowItWorks(context, topic),
      );
}

String _pct(num v) => '${(v * 100).round()}%';

/// "Why this priority" for one complaint: the factor breakdown, and for staff the duplicates,
/// photo matches, reporter record and suggested technician the server worked out.
class WhyPriority extends StatelessWidget {
  const WhyPriority({super.key, required this.state, required this.ticket, required this.analysis});
  final AppState state;
  final Json ticket;
  final Json? analysis;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final a = analysis;
    final p = obj(a, 'priority');
    final listed = state.tickets.where((t) => str(t, 'id') == str(ticket, 'id')).firstOrNull;
    final score = a != null ? num_(p, 'score') : num_(listed, 'priority_score');
    final band = a != null ? str(p, 'band') : str(listed, 'priority_band');
    if (band.isEmpty) return const SizedBox.shrink();
    final factors = list(p, 'factors');
    final cred = obj(a, 'credibility');
    final dups = list(a, 'duplicates');
    final reuse = list(a, 'reuse');
    final suggestion = obj(a, 'suggestion');
    final tech = state.members.where((m) => str(m, 'id') == str(suggestion, 'technicianId')).firstOrNull;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 8, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Why this priority', style: text.titleLarge)),
            const _InfoButton('priority'),
          ]),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('$score', style: text.headlineMedium?.copyWith(fontSize: 40, color: bandColor(band), height: 1)),
              Text(' / 100', style: text.bodyMedium),
              const Spacer(),
              PriorityBadge(score: score, band: band),
            ]),
          ),
          if (factors.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final f in factors)
              Padding(
                padding: const EdgeInsets.only(bottom: 10, right: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(str(f, 'label'), style: text.titleSmall)),
                    Text('+${dbl(f, 'contribution').toStringAsFixed(1)}', style: measured(color: Palette.accent)),
                  ]),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: dbl(f, 'value').clamp(0, 1), minHeight: 8, color: Palette.bmsBlue, backgroundColor: Palette.sunk),
                  ),
                  const SizedBox(height: 3),
                  Text('${str(f, 'detail')} · weight ${_pct(dbl(f, 'weight'))}', style: text.bodySmall),
                ]),
              ),
          ] else if (a == null) ...[
            const SizedBox(height: 8),
            Padding(padding: const EdgeInsets.only(right: 10), child: Text('Staff see the full breakdown: severity, safety words, how many are affected and how long it has waited.', style: text.bodySmall)),
          ],
          if (a != null) ...[
            const Divider(height: 24),
            if (cred.isNotEmpty)
              _Fact(Icons.verified_user_outlined, 'Reporter record: ${str(cred, 'label')}',
                  '${_pct(dbl(cred, 'score'))} reliable (95% range ${_pct(dbl(cred, 'low'))}–${_pct(dbl(cred, 'high'))}) from ${num_(cred, 'reports')} checked report${num_(cred, 'reports') == 1 ? '' : 's'}',
                  topic: 'reporters'),
            if (str(suggestion, 'jobId').isNotEmpty)
              _Fact(Icons.engineering_outlined, tech == null ? 'No one free to suggest' : 'Suggested: ${str(tech, 'name')}',
                  tech == null ? 'Everyone who covers this site is at capacity.' : 'Workload ${_pct(dbl(suggestion, 'load'))} · skill match ${_pct(dbl(suggestion, 'affinity'))}',
                  topic: 'assign'),
            _Fact(Icons.copy_all_outlined, dups.isEmpty ? 'No likely duplicates' : '${dups.length} possible duplicate${dups.length == 1 ? '' : 's'}',
                dups.isEmpty ? 'Nothing similar nearby in the last 10 days.' : dups.map((d) => '${str(d, 'ticketNo')} (${_pct(dbl(d, 'score'))} match)').join(', '),
                topic: 'duplicates',
                onTap: dups.isEmpty ? null : () => _open(context, str(dups.first, 'id'))),
            _Fact(Icons.image_search_outlined, reuse.isEmpty ? 'Photo looks original' : 'Same photo as ${reuse.map((r) => str(r, 'ticketNo')).join(', ')}',
                reuse.isEmpty ? (str(a, 'photoHash').isEmpty ? 'No photo fingerprint for this report.' : 'No other complaint uses this picture.') : '${num_(reuse.first, 'distance')} of 64 bits differ',
                topic: 'photos',
                warn: reuse.isNotEmpty,
                onTap: reuse.isEmpty ? null : () => _open(context, str(reuse.first, 'id'))),
          ],
        ]),
      ),
    );
  }

  void _open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicketScreen(state: state, ticketId: id)));
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.title, this.detail, {required this.topic, this.onTap, this.warn = false});
  final IconData icon;
  final String title;
  final String detail;
  final String topic;
  final VoidCallback? onTap;
  final bool warn;
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: Icon(icon, color: warn ? Palette.red : Palette.accent),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: warn ? Palette.red : null)),
        subtitle: Text(detail),
        onTap: onTap,
        trailing: _InfoButton(topic),
      );
}

// ---------- The Insights tab ----------

class InsightsTab extends StatefulWidget {
  const InsightsTab({super.key, required this.state});
  final AppState state;
  @override
  State<InsightsTab> createState() => _InsightsTabState();
}

class _InsightsTabState extends State<InsightsTab> with AutomaticKeepAliveClientMixin {
  Json? _data;
  String _error = '';
  bool _loading = true;

  AppState get s => widget.state;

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
      final d = await s.api.insights(s.orgId);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Json? _ticket(String id) => list(_data, 'tickets').where((t) => str(t, 'id') == id).firstOrNull;
  Json? _listed(String id) => s.tickets.where((t) => str(t, 'id') == id).firstOrNull;
  String _name(String id) => str(_ticket(id), 'ticketNo', 'A complaint');
  String _title(String id) => str(_ticket(id), 'title');
  String _place(String id) {
    final t = _listed(id);
    return [str(t, 'building'), str(t, 'room')].where((v) => v.isNotEmpty).join(', ');
  }

  void _open(String id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TicketScreen(state: s, ticketId: id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final text = Theme.of(context).textTheme;
    if (_data == null) {
      return Center(child: _loading ? const CircularProgressIndicator(color: Palette.accent) : Padding(padding: const EdgeInsets.all(24), child: Note(_error, error: true)));
    }
    final tickets = list(_data, 'tickets');
    final open = tickets.where((t) => !['resolved', 'closed'].contains(str(t, 'status')) && !['duplicate', 'not_confirmed'].contains(str(t, 'verification'))).toList()
      ..sort((a, b) => num_(obj(b, 'priority'), 'score').compareTo(num_(obj(a, 'priority'), 'score')));
    final assignments = list(obj(_data, 'assignments'), 'suggestions');
    final techs = {for (final t in list(_data, 'technicians')) str(t, 'id'): t};
    final dups = list(_data, 'duplicates');
    final reuse = list(_data, 'reuse');
    final hotspots = list(_data, 'hotspots');
    final reporters = list(_data, 'reporters').where((r) => num_(obj(r, 'credibility'), 'reports') > 0).toList()
      ..sort((a, b) => dbl(obj(a, 'credibility'), 'score').compareTo(dbl(obj(b, 'credibility'), 'score')));
    final trend = list(_data, 'trend');

    return RefreshIndicator(
      color: Palette.accent,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 40), children: [
        const Eyebrow('Insights'),
        const SizedBox(height: 10),
        Text('What the system noticed', style: text.headlineSmall),
        const SizedBox(height: 6),
        Text('${tickets.length} complaints checked by 8 algorithms on the server. Tap ⓘ on any card to see how it works.', style: text.bodyMedium),
        if (_error.isNotEmpty) ...[const SizedBox(height: 12), Note(_error, error: true)],
        const SizedBox(height: 18),

        _Panel(title: 'Fix first', topic: 'priority', children: [
          if (open.isEmpty) const _None('Nothing open right now.'),
          for (final t in open.take(5))
            _Row(
              leading: PriorityBadge(score: num_(obj(t, 'priority'), 'score'), band: str(obj(t, 'priority'), 'band')),
              title: str(t, 'title'),
              subtitle: [str(t, 'ticketNo'), _place(str(t, 'id'))].where((v) => v.isNotEmpty).join(' · '),
              onTap: () => _open(str(t, 'id')),
            ),
        ]),

        _Panel(title: 'Jobs to assign', topic: 'assign', children: [
          if (assignments.isEmpty) const _None('No verified complaint is waiting for a technician.'),
          for (final a in assignments)
            _Row(
              leading: const Icon(Icons.engineering_outlined, color: Palette.accent),
              title: _title(str(a, 'jobId')),
              subtitle: str(a, 'technicianId').isEmpty
                  ? 'No one free who covers this site'
                  : '→ ${str(techs[str(a, 'technicianId')], 'name', 'Staff member')} · workload ${_pct(dbl(a, 'load'))} · skill ${_pct(dbl(a, 'affinity'))}',
              onTap: () => _open(str(a, 'jobId')),
            ),
        ]),

        _Panel(title: 'Possible duplicates', topic: 'duplicates', children: [
          if (dups.isEmpty) const _None('No two complaints look like the same fault.'),
          for (final d in dups.take(6))
            _Row(
              leading: _Score(dbl(obj(d, 'match'), 'score')),
              title: '${_name(str(d, 'a'))} and ${_name(str(d, 'b'))}',
              subtitle: () {
                final parts = obj(obj(d, 'match'), 'parts');
                return 'wording ${_pct(dbl(parts, 'text'))} · place ${_pct(dbl(parts, 'space'))} · time ${_pct(dbl(parts, 'time'))}${parts['photo'] != null ? ' · photo ${_pct(dbl(parts, 'photo'))}' : ''}';
              }(),
              onTap: () => _open(str(d, 'a')),
            ),
        ]),

        _Panel(title: 'Photos to check', topic: 'photos', children: [
          if (reuse.isEmpty) const _None('Every photo is different.'),
          for (final r in reuse.take(6))
            _Row(
              leading: const Icon(Icons.image_search_outlined, color: Palette.red),
              title: '${_name(str(r, 'a'))} and ${_name(str(r, 'b'))} share a photo',
              subtitle: '${num_(r, 'distance')} of 64 bits differ',
              onTap: () => _open(str(r, 'a')),
            ),
        ]),

        _Panel(title: 'Repeated problems', topic: 'hotspots', children: [
          if (hotspots.isEmpty) const _None('No place has 4 or more complaints within a week.'),
          for (final h in hotspots)
            _Row(
              leading: const Icon(Icons.local_fire_department_outlined, color: Palette.cta),
              title: '${(h['members'] as List? ?? const []).length} complaints${() {
                final ids = (h['members'] as List? ?? const []).map((e) => '$e').toList();
                final place = ids.isEmpty ? '' : _place(ids.first);
                return place.isEmpty ? '' : ' at $place';
              }()}',
              subtitle: () {
                final cats = obj(h, 'categories').entries.toList()..sort((a, b) => (b.value as num).compareTo(a.value as num));
                final days = math.max(1, ((num_(h, 'end') - num_(h, 'start')) / 86400000).ceil());
                return 'within ${dbl(h, 'radius').round()} m over $days day${days == 1 ? '' : 's'} · ${cats.map((e) => '${e.key} ${e.value}').join(', ')}';
              }(),
              onTap: (h['members'] as List?)?.isNotEmpty == true ? () => _open('${(h['members'] as List).first}') : null,
            ),
        ]),

        _Panel(title: 'Reporter track record', topic: 'reporters', children: [
          if (reporters.isEmpty) const _None('No reports have been checked yet.'),
          for (final r in reporters.take(6))
            _Row(
              leading: _Score(dbl(obj(r, 'credibility'), 'score')),
              title: str(r, 'name', 'Reporter'),
              subtitle: '${str(obj(r, 'credibility'), 'label')} · ${num_(r, 'verified')} verified, ${num_(r, 'rejected')} not confirmed',
            ),
        ]),

        _Panel(title: 'Last 8 weeks', topic: 'trend', children: [_Trend(trend)]),

        _Panel(title: 'Try the category guesser', topic: 'classifier', children: [_Classifier(state: s)]),
      ]),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.topic, required this.children});
  final String title;
  final String topic;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 8, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
              _InfoButton(topic),
            ]),
            Text(howItWorks[topic]!.$1, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Palette.accent)),
            const SizedBox(height: 8),
            Padding(padding: const EdgeInsets.only(right: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
          ]),
        ),
      );
}

class _None extends StatelessWidget {
  const _None(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(message, style: Theme.of(context).textTheme.bodyMedium));
}

class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, required this.subtitle, this.onTap});
  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            SizedBox(width: 84, child: Align(alignment: Alignment.centerLeft, child: leading)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            if (onTap != null) const Icon(Icons.chevron_right, color: Palette.muted),
          ]),
        ),
      );
}

class _Score extends StatelessWidget {
  const _Score(this.value);
  final double value;
  @override
  Widget build(BuildContext context) => Text(_pct(value), style: measured(size: 18, color: Palette.accent));
}

class _Trend extends StatelessWidget {
  const _Trend(this.weeks);
  final List<Json> weeks;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (weeks.isEmpty) return const _None('No data yet.');
    final top = math.max(1, weeks.fold<int>(0, (m, w) => math.max(m, math.max(num_(w, 'reported'), num_(w, 'resolved')))));
    Widget bar(int v, Color c) => Container(
          width: 9,
          height: 4 + 96 * v / top,
          decoration: BoxDecoration(color: v == 0 ? Palette.line : c, borderRadius: BorderRadius.circular(3)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 130,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final w in weeks)
            Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [bar(num_(w, 'reported'), Palette.bmsBlue), const SizedBox(width: 2), bar(num_(w, 'resolved'), Palette.green)]),
              const SizedBox(height: 6),
              Text(_week(num_(w, 'from')), style: text.bodySmall?.copyWith(fontSize: 10)),
            ]),
        ]),
      ),
      const SizedBox(height: 10),
      Row(children: [
        _Key(Palette.bmsBlue, 'Reported ${weeks.fold<int>(0, (s, w) => s + num_(w, 'reported'))}'),
        const SizedBox(width: 16),
        _Key(Palette.green, 'Fixed ${weeks.fold<int>(0, (s, w) => s + num_(w, 'resolved'))}'),
      ]),
    ]);
  }

  static String _week(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]}';
  }
}

class _Key extends StatelessWidget {
  const _Key(this.color, this.label);
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ]);
}

/// Type a complaint and watch the Naive Bayes model pick a category, live, on the phone.
class _Classifier extends StatefulWidget {
  const _Classifier({required this.state});
  final AppState state;
  @override
  State<_Classifier> createState() => _ClassifierState();
}

class _ClassifierState extends State<_Classifier> {
  late final NaiveBayes _model = campusModel(widget.state.tickets
      .where((t) => str(t, 'verification') == 'verified')
      .map((t) => ('${str(t, 'title')} ${str(t, 'item')}', str(t, 'category'))));
  final _text = TextEditingController(text: 'Water leaking from the tap in the 2nd floor washroom');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = tokenize(_text.text).isEmpty ? null : _model.predict(_text.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Trained on ${_model.total} examples, right here on the phone.', style: text.bodySmall),
      const SizedBox(height: 10),
      TextField(
        controller: _text,
        minLines: 1,
        maxLines: 3,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Describe a problem', hintText: 'e.g. projector shows no signal'),
      ),
      const SizedBox(height: 12),
      if (r != null) ...[
        for (final p in r.predictions.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Icon(categoryIcon(p.label), size: 18, color: Palette.accent),
              const SizedBox(width: 8),
              SizedBox(width: 120, child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: p.probability, minHeight: 10, color: p == r.top ? Palette.bmsBlue : Palette.muted, backgroundColor: Palette.sunk),
                ),
              ),
              SizedBox(width: 48, child: Text(_pct(p.probability), textAlign: TextAlign.right, style: measured())),
            ]),
          ),
        if (r.evidence.isNotEmpty)
          Text('Deciding words: ${r.evidence.map((e) => '"${e.word}"').join(', ')}', style: text.bodySmall),
      ],
    ]);
  }
}
