import 'dart:math' as math;

import 'algorithm_data.dart';

/// A Dart port of the category classifier in lib/algorithms.ts, so the app can suggest a category
/// while someone types, with no network call. The server stays the source of truth: it scores
/// priority, duplicates, photos and assignments itself, and the app only shows those results.
/// test/algorithms_test.dart checks this port against the server's own answers.

/// Light suffix stemmer: joins leak/leaking/leaked/leaks. Same rules as the server.
String stem(String word) {
  if (word.length > 5 && word.endsWith('ing')) return word.substring(0, word.length - 3);
  if (word.length > 4 && word.endsWith('ies')) return '${word.substring(0, word.length - 3)}y';
  if (word.length > 4 && word.endsWith('ed')) return word.substring(0, word.length - 2);
  if (word.length > 3 && word.endsWith('s') && !word.endsWith('ss')) return word.substring(0, word.length - 1);
  return word;
}

/// Abbreviations that punctuation would split into single letters: a/c, a.c → ac; w.c → wc; r.o → ro; wi-fi → wifi.
final _joins = <(RegExp, String)>[
  (RegExp(r'\ba ?[./] ?c\b'), 'ac'),
  (RegExp(r'\bw ?[./] ?c\b'), 'wc'),
  (RegExp(r'\br ?[./] ?o\b'), 'ro'),
  (RegExp(r'\bwi ?-? ?fi\b'), 'wifi'),
];
final _notWord = RegExp(r'[^a-z0-9\s]');
final _space = RegExp(r'\s+');
final _digits = RegExp(r'^\d+$');

/// The server lower-cases and applies Unicode NFKD, then drops anything outside a–z and 0–9, so an accented
/// letter keeps its base letter. Dart has no NFKD, so the accented Latin letters people actually type are mapped here.
const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ō': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ý': 'y', 'ÿ': 'y',
};
String _fold(String text) {
  final lower = text.toLowerCase();
  if (!lower.runes.any((r) => r > 127)) return lower;
  return lower.split('').map((c) => _accents[c] ?? c).join();
}

/// The words of a text as typed: lower-case, punctuation removed, one-letter words, numbers and stop words dropped.
List<String> _words(String text, [Set<String>? drop]) {
  var t = _fold(text);
  for (final (pattern, joined) in _joins) {
    t = t.replaceAll(pattern, joined);
  }
  return t
      .replaceAll(_notWord, ' ')
      .split(_space)
      .where((w) => w.length > 1 && !stopWords.contains(w) && !(drop?.contains(w) ?? false) && !_digits.hasMatch(w))
      .toList();
}

List<String> tokenize(String text) => _words(text).map(stem).toList();

/// Character n-grams of one word with boundary marks, so misspellings share most of them: projecter ≈ projector.
List<String> charGrams(String word, List<int> sizes) {
  final w = '<$word>';
  return [
    for (final n in sizes)
      for (var i = 0; i + n <= w.length; i++) w.substring(i, i + n),
  ];
}

typedef _Feature = ({String term, String word});

({List<_Feature> words, List<_Feature> grams}) _features(String text, List<int>? sizes) {
  final ws = _words(text, fillerWords);
  return (
    words: [for (final w in ws) (term: stem(w), word: w)],
    grams: sizes == null ? const [] : [for (final w in ws) for (final g in charGrams(w, sizes)) (term: g, word: w)],
  );
}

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

class _Table {
  final tokens = <String, double>{};
  final counts = <String, Map<String, double>>{};
  final totals = <String, double>{};
  void tally(String label, Iterable<String> terms, double n) {
    final bag = counts.putIfAbsent(label, () => {});
    for (final t in terms) {
      bag[t] = (bag[t] ?? 0) + n;
      tokens[label] = (tokens[label] ?? 0) + n;
      totals[t] = (totals[t] ?? 0) + n;
    }
  }

  bool known(String term) => (totals[term] ?? 0) > 1e-9;
  int get size => math.max(1, totals.length);
  double logLikelihood(String label, String term, double alpha) =>
      math.log(((counts[label]?[term] ?? 0) + alpha) / ((tokens[label] ?? 0) + alpha * size));
}

/// Multinomial Naive Bayes over word stems and their character 3- and 4-grams, with Laplace smoothing.
/// Each category-lexicon word counts as extra occurrences, so short complaints classify well before there is history.
class NaiveBayes {
  NaiveBayes._(this.classes, this.documents, this.total, this._words, this._grams);

  factory NaiveBayes.train(List<(String, String)> examples) {
    final s = classifierSettings;
    final sizes = s.gramWeight > 0 ? s.gramSizes : null;
    final documents = <String, int>{};
    final words = _Table(), grams = _Table();
    void add(String label, String text, double n) {
      final f = _features(text, sizes);
      words.tally(label, f.words.map((x) => x.term), n);
      if (sizes != null) grams.tally(label, f.grams.map((x) => x.term), n);
    }

    for (final (text, label) in examples) {
      documents[label] = (documents[label] ?? 0) + 1;
      add(label, text, 1);
    }
    for (final MapEntry(key: label, value: list) in categoryLexicon.entries) {
      if (documents[label] != null) add(label, list, s.lexiconWeight.toDouble());
    }
    return NaiveBayes._(documents.keys.toList()..sort(), documents, examples.length, words, sizes == null ? null : grams);
  }

  final List<String> classes;
  final Map<String, int> documents;
  final int total;
  final _Table _words;
  final _Table? _grams;

  double _wordLL(String c, String term) => _words.logLikelihood(c, term, classifierSettings.alpha);
  double _gramLL(String c, String term) => _grams == null ? 0 : classifierSettings.gramWeight * _grams.logLikelihood(c, term, classifierSettings.gramAlpha);

  /// P(c | text) ∝ P(c) · Π P(w | c) · Π P(g | c)^λ over known words w and n-grams g, in log space, normalised with
  /// log-sum-exp. Evidence: the typed words that most favour the winner over the runner-up.
  ClassifierResult predict(String text) {
    if (total == 0) return const ClassifierResult([], []);
    final f = _features(text, _grams == null ? null : classifierSettings.gramSizes);
    final words = f.words.where((x) => _words.known(x.term)).toList();
    final grams = _grams == null ? const <_Feature>[] : f.grams.where((x) => _grams.known(x.term)).toList();
    final scores = [
      for (final c in classes)
        (
          c,
          math.log(documents[c]! / total) +
              words.fold<double>(0, (s, x) => s + _wordLL(c, x.term)) +
              grams.fold<double>(0, (s, x) => s + _gramLL(c, x.term)),
        ),
    ];
    final max = scores.map((x) => x.$2).reduce(math.max);
    final z = scores.fold<double>(0, (s, x) => s + math.exp(x.$2 - max));
    final predictions = _stableSort([for (final (c, s) in scores) Prediction(c, math.exp(s - max) / z)], (a, b) => b.probability.compareTo(a.probability));
    if (predictions.length < 2) return ClassifierResult(predictions, const []);
    final first = predictions[0].label, second = predictions[1].label;
    final byWord = <String, double>{};
    for (final x in words) {
      byWord[x.word] = (byWord[x.word] ?? 0) + _wordLL(first, x.term) - _wordLL(second, x.term);
    }
    for (final x in grams) {
      byWord[x.word] = (byWord[x.word] ?? 0) + _gramLL(first, x.term) - _gramLL(second, x.term);
    }
    final evidence = _stableSort([for (final e in byWord.entries) if (e.value > 0) Evidence(e.key, e.value)], (a, b) => b.weight.compareTo(a.weight));
    return ClassifierResult(predictions, evidence.take(5).toList());
  }
}

/// JavaScript's sort is stable; Dart's is not guaranteed to be, so ties keep their original order here too.
List<T> _stableSort<T>(List<T> items, int Function(T, T) compare) {
  final indexed = [for (var i = 0; i < items.length; i++) (i, items[i])];
  indexed.sort((a, b) {
    final c = compare(a.$2, b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final (_, item) in indexed) item];
}

/// The model the app uses: the same training set as the website (lib/classifier-training.ts): the seed examples,
/// the campus-style complaint set, and this campus's complaints that staff have verified.
NaiveBayes campusModel(Iterable<(String, String)> verifiedHistory) => NaiveBayes.train([...seedCorpus, ...realisticTrain, ...verifiedHistory]);
