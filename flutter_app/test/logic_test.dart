import 'package:campuscare/state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('status labels follow the server rules', () {
    expect(statusOf({'verification': 'pending', 'status': 'awaiting_assignment'}), 'Pending verification');
    expect(statusOf({'verification': 'verified', 'status': 'in_progress'}), 'In progress');
    expect(statusOf({'verification': 'verified', 'status': 'resolved', 'reopen': 'pending'}), 'Reopening requested');
  });

  test('a student can confirm or reopen their own fixed complaint', () {
    final t = {'verification': 'verified', 'status': 'resolved'};
    final ids = actionsFor(t, {'role': 'reporter', 'id': 'm1'}, true).map((a) => a.$1);
    expect(ids, containsAll(['close', 'request_reopen', 'comment']));
    expect(ids, isNot(contains('assign')));
  });

  test('a technician only works on complaints assigned to them', () {
    final t = {'verification': 'verified', 'status': 'assigned', 'assignee_id': 'tech1'};
    expect(actionsFor(t, {'role': 'technician', 'id': 'tech1'}, false).map((a) => a.$1), contains('start'));
    expect(actionsFor(t, {'role': 'technician', 'id': 'tech2'}, false), isEmpty);
  });
}
