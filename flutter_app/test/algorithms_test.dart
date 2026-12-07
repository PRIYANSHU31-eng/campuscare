import 'package:campuscare/algorithms.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected values come from the server's lib/algorithms.ts, so the app's suggestion matches the website's.
void main() {
  final model = campusModel(const []);
  const cases = [
    ('Water leaking from the tap in the washroom', 'Plumbing', 0.8309899586, ['washroom', 'tap', 'leaking'], ['water', 'leak', 'tap', 'washroom']),
    ('Projector not showing anything, HDMI broken', 'Classroom technology', 0.8003077446, ['projector', 'hdmi', 'showing'], ['projector', 'show', 'anyth', 'hdmi', 'broken']),
    ('Fan making noise and sparking near the switch', 'Electrical', 0.6040300006, ['fan', 'sparking', 'switch'], ['fan', 'mak', 'noise', 'spark', 'switch']),
    ('Lift stuck on second floor with people inside', 'Lifts', 0.9285949756, ['lift', 'stuck', 'people', 'inside'], ['lift', 'stuck', 'people', 'inside']),
    ('The chairs are broken', 'Furniture', 0.6914703919, ['chairs', 'broken'], ['chair', 'broken']),
    ('cooler water is dirty', 'Drinking water', 0.950956457, ['cooler', 'water', 'dirty'], ['cooler', 'water', 'dirty']),
  ];
  for (final (text, label, probability, evidence, tokens) in cases) {
    test('classifies "$text" like the server', () {
      expect(tokenize(text), tokens);
      final r = model.predict(text);
      expect(r.top!.label, label);
      expect(r.top!.probability, closeTo(probability, 1e-9));
      expect(r.evidence.map((e) => e.word).toList(), evidence);
    });
  }
  test('stemming joins word forms', () {
    expect(['leaking', 'leaked', 'leaks', 'batteries'].map(stem).toList(), ['leak', 'leak', 'leak', 'battery']);
  });
}
