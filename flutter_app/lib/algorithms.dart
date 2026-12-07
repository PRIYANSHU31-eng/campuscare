import 'dart:math' as math;

import 'algorithm_data.dart';

/// A Dart port of the text algorithms in lib/algorithms.ts, so the app can suggest a category
/// while someone types, with no network call. The server stays the source of truth: it scores
/// priority, duplicates, photos and assignments itself, and the app only shows those results.

/// Light suffix stemmer: joins leak/leaking/leaked/leaks. Same rules as the server.
String stem(String word) {
  if (word.length > 5 && word.endsWith('ing')) return word.substring(0, word.length - 3);
  if (word.length > 4 && word.endsWith('ies')) return '${word.substring(0, word.length - 3)}y';
  if (word.length > 4 && word.endsWith('ed')) return word.substring(0, word.length - 2);
  if (word.length > 3 && word.endsWith('s') && !word.endsWith('ss')) return word.substring(0, word.length - 1);
  return word;
}

final _notWord = RegExp(r'[^a-z0-9\s]');
final _space = RegExp(r'\s+');
final _digits = RegExp(r'^\d+$');

List<String> _words(String text) => text.toLowerCase().replaceAll(_notWord, ' ').split(_space);

List<String> tokenize(String text) =>
    _words(text).where((w) => w.length > 1 && !stopWords.contains(w) && !_digits.hasMatch(w)).map(stem).toList();

class Prediction {
  const Prediction(this.label, this.probability);
  final String label;
  final double probability;
}

class Evidence {
  const Evidence(this.word, this.weight);
  final String word;
  final double weight;
}

class ClassifierResult {
  const ClassifierResult(this.predictions, this.evidence);
  final List<Prediction> predictions;
  final List<Evidence> evidence;
  Prediction? get top => predictions.isEmpty ? null : predictions.first;
}

/// Multinomial Naive Bayes with Laplace smoothing. Each word in the category lexicon counts as
/// [lexiconWeight] extra occurrences, so short complaints classify well before there is history.
class NaiveBayes {
  NaiveBayes._(this.classes, this.alpha, this.vocabulary, this.documents, this.tokens, this.counts, this.total);

  factory NaiveBayes.train(List<(String, String)> examples, {double alpha = 1, Map<String, String>? lexicon = categoryLexicon, int lexiconWeight = 2}) {
    final documents = <String, int>{}, tokens = <String, int>{}, counts = <String, Map<String, int>>{}, vocab = <String>{};
    void add(String label, String term, int n) {
      final bag = counts.putIfAbsent(label, () => {});
      bag[term] = (bag[term] ?? 0) + n;
      tokens[label] = (tokens[label] ?? 0) + n;
      vocab.add(term);
    }

    for (final (text, label) in examples) {
      documents[label] = (documents[label] ?? 0) + 1;
      for (final t in tokenize(text)) {
        add(label, t, 1);
      }
    }
    if (lexicon != null) {
      for (final MapEntry(key: label, value: words) in lexicon.entries) {
        if (documents[label] == null) continue;
        for (final t in tokenize(words)) {
          add(label, t, lexiconWeight);
        }
      }
    }
    return NaiveBayes._(documents.keys.toList()..sort(), alpha, vocab, documents, tokens, counts, examples.length);
  }

  final List<String> classes;
  final double alpha;
  final Set<String> vocabulary;
  final Map<String, int> documents;
  final Map<String, int> tokens;
  final Map<String, Map<String, int>> counts;
  final int total;

  double _logLikelihood(String label, String term) {
    final v = vocabulary.isEmpty ? 1 : vocabulary.length;
    return math.log(((counts[label]?[term] ?? 0) + alpha) / ((tokens[label] ?? 0) + alpha * v));
  }

  /// Posterior P(c | text) in log space, normalised with log-sum-exp. Evidence lists the words
  /// that most favour the winner over the runner-up: log P(w | c1) − log P(w | c2).
  ClassifierResult predict(String text) {
    if (total == 0) return const ClassifierResult([], []);
    final terms = tokenize(text).where((t) => vocabulary.isEmpty || vocabulary.contains(t)).toList();
    final scores = [
      for (final c in classes) (c, math.log(documents[c]! / total) + terms.fold<double>(0, (s, t) => s + _logLikelihood(c, t))),
    ];
    final max = scores.map((x) => x.$2).reduce(math.max);
    final z = scores.fold<double>(0, (s, x) => s + math.exp(x.$2 - max));
    final predictions = [for (final (c, s) in scores) Prediction(c, math.exp(s - max) / z)]..sort((a, b) => b.probability.compareTo(a.probability));
    if (predictions.length < 2) return ClassifierResult(predictions, const []);
    final surface = <String, String>{};
    for (final w in _words(text)) {
      if (w.isNotEmpty) surface.putIfAbsent(stem(w), () => w);
    }
    final first = predictions[0].label, second = predictions[1].label;
    final evidence = [
      for (final t in terms.toSet()) Evidence(surface[t] ?? t, _logLikelihood(first, t) - _logLikelihood(second, t)),
    ].where((e) => e.weight > 0).toList()
      ..sort((a, b) => b.weight.compareTo(a.weight));
    return ClassifierResult(predictions, evidence.take(5).toList());
  }
}

/// The model the app uses: the seed examples plus every complaint this person can see,
/// the same training set the website's report form uses.
NaiveBayes campusModel(Iterable<(String, String)> history) => NaiveBayes.train([...seedCorpus, ...history]);
