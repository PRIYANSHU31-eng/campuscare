import 'dart:convert';
import 'dart:io';

import 'package:campuscare/algorithms.dart';
import 'package:flutter_test/flutter_test.dart';

// test/fixtures/classifier_expected.json holds the server's own answers (lib/algorithms.ts, trained like the
// website with no campus history yet) for every hand-written hard case, a third of the unseen-wording test set
// and some tricky inputs. The app must give the same category, probabilities and deciding words.
void main() {
  final model = campusModel(const []);
  final cases = (jsonDecode(File('test/fixtures/classifier_expected.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();

  test('the fixture covers the server test sets', () => expect(cases.length, greaterThan(300)));

  test('tokens, categories, probabilities and evidence match the server', () {
    var checked = 0;
    for (final c in cases) {
      final text = c['text'] as String;
      expect(tokenize(text), (c['tokens'] as List).cast<String>(), reason: text);
      final r = model.predict(text);
      final top = (c['top'] as List).cast<List>();
      for (var i = 0; i < top.length; i++) {
        expect(r.predictions[i].label, top[i][0], reason: '$text (rank ${i + 1})');
        expect(r.predictions[i].probability, closeTo((top[i][1] as num).toDouble(), 1e-9), reason: text);
      }
      final evidence = (c['evidence'] as List).cast<List>();
      expect(r.evidence.map((e) => e.word).toList(), evidence.map((e) => e[0]).toList(), reason: text);
      for (var i = 0; i < evidence.length; i++) {
        expect(r.evidence[i].weight, closeTo((evidence[i][1] as num).toDouble(), 1e-9), reason: text);
      }
      checked++;
    }
    expect(checked, cases.length);
  });

  test('typos and short forms land in the right category', () {
    expect(model.predict('projecter not wrking').top!.label, 'Classroom technology');
    expect(model.predict('a/c not cooling').top!.label, 'Appliances');
  });

  test('stemming joins word forms', () {
    expect(['leaking', 'leaked', 'leaks', 'batteries'].map(stem).toList(), ['leak', 'leak', 'leak', 'battery']);
  });
}
