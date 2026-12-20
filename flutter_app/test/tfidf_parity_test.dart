import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/nlp/text_normalizer.dart';
import 'package:sakuchat/nlp/tfidf_classifier.dart';

void main() {
  late TfidfClassifier classifier;
  late File modelFile;
  late List<dynamic> goldenCases;

  setUpAll(() {
    modelFile = File('assets/nlp_model.json');
    expect(modelFile.existsSync(), isTrue, reason: 'assets/nlp_model.json must exist');

    final modelJson = modelFile.readAsStringSync();
    classifier = TfidfClassifier.fromJsonString(modelJson);

    final goldenFile = File('../ml/golden_test_cases.json');
    expect(
      goldenFile.existsSync(),
      isTrue,
      reason: 'ml/golden_test_cases.json must exist for Python<->Dart parity tests',
    );
    goldenCases = jsonDecode(goldenFile.readAsStringSync()) as List<dynamic>;
  });

  test('nlp_model.json stays strictly under 500 KB contract', () {
    final sizeBytes = modelFile.lengthSync();
    expect(sizeBytes, lessThan(500 * 1024));
    expect(classifier.metadata.vocabSize, greaterThan(500));
  });

  test('Dart TF-IDF + LogisticRegression matches Python scikit-learn golden vectors (< 1e-3)', () {
    expect(goldenCases.length, greaterThanOrEqualTo(20));

    for (final rawCase in goldenCases) {
      final tc = rawCase as Map<String, dynamic>;
      final rawText = tc['raw_text'] as String;
      final expectedClean = tc['clean_text'] as String;
      final expectedType = tc['expected_type'] as String;
      final expectedCategory = tc['expected_category'] as String;
      final expectedTypeProbs =
          (tc['expected_type_probs'] as Map<String, dynamic>);
      final expectedCatProbs =
          (tc['expected_category_probs'] as Map<String, dynamic>);

      final dartClean = TextNormalizer.normalizeForNlp(rawText);
      expect(
        dartClean,
        expectedClean,
        reason: 'Normalizer mismatch on "$rawText"',
      );

      final result = classifier.predictRaw(dartClean);
      expect(
        result.rawType,
        expectedType,
        reason: 'Type mismatch on "$rawText"',
      );
      expect(
        result.rawCategory,
        expectedCategory,
        reason: 'Category mismatch on "$rawText"',
      );

      for (final entry in expectedTypeProbs.entries) {
        final pyProb = (entry.value as num).toDouble();
        final dartProb = result.typeProbs[entry.key]!;
        expect(
          (dartProb - pyProb).abs(),
          lessThan(1e-3),
          reason:
              'Type prob mismatch for "$rawText" class "${entry.key}": dart=$dartProb py=$pyProb',
        );
      }

      for (final entry in expectedCatProbs.entries) {
        final pyProb = (entry.value as num).toDouble();
        final dartProb = result.categoryProbs[entry.key]!;
        expect(
          (dartProb - pyProb).abs(),
          lessThan(1e-3),
          reason:
              'Category prob mismatch for "$rawText" class "${entry.key}": dart=$dartProb py=$pyProb',
        );
      }
    }
  });

  test('OOV phrase triggers needsReview = true safely', () {
    final res = classifier.classify('qzxwyv plmokn');
    expect(res.matchedFeatureCount, 0);
    expect(res.needsReview, isTrue);
    expect(res.type, 'Pengeluaran');
    expect(res.category, 'Lainnya');
  });
}
