import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../core/constants.dart';

class ModelMetadata {
  final String version;
  final String createdAt;
  final int datasetSize;
  final int vocabSize;
  final double typeAccuracy;
  final double typeF1Macro;
  final double categoryAccuracy;
  final double categoryF1Macro;
  final double confidenceThreshold;
  final int fileSizeBytes;

  const ModelMetadata({
    required this.version,
    required this.createdAt,
    required this.datasetSize,
    required this.vocabSize,
    required this.typeAccuracy,
    required this.typeF1Macro,
    required this.categoryAccuracy,
    required this.categoryF1Macro,
    required this.confidenceThreshold,
    required this.fileSizeBytes,
  });

  double get fileSizeKb => fileSizeBytes / 1024.0;
}

/// Memory-compact multiclass linear head backed by flat Float32List buffers.
class LinearHead {
  final List<String> classes;
  final int vocabSize;
  final Float32List intercept;
  final Float32List weights; // row-major: [c * vocabSize + featIdx]

  const LinearHead({
    required this.classes,
    required this.vocabSize,
    required this.intercept,
    required this.weights,
  });

  factory LinearHead.fromJson(Map<String, dynamic> json, int vocabSize) {
    final classes = (json['classes'] as List).cast<String>();
    final numClasses = classes.length;

    final rawIntercept = json['intercept'] as List;
    final intercept = Float32List(numClasses);
    for (var c = 0; c < numClasses; c++) {
      intercept[c] = (rawIntercept[c] as num).toDouble();
    }

    final rawWeights = json['weights'] as List;
    final weights = Float32List(numClasses * vocabSize);
    for (var c = 0; c < numClasses; c++) {
      final row = rawWeights[c] as List;
      final offset = c * vocabSize;
      for (var i = 0; i < vocabSize; i++) {
        weights[offset + i] = (row[i] as num).toDouble();
      }
    }

    return LinearHead(
      classes: classes,
      vocabSize: vocabSize,
      intercept: intercept,
      weights: weights,
    );
  }

  /// Computes multiclass softmax probabilities using a sparse TF-IDF vector.
  Map<String, double> predictProba(Map<int, double> sparseVector) {
    final numClasses = classes.length;
    final logits = Float64List(numClasses);

    var maxLogit = double.negativeInfinity;
    for (var c = 0; c < numClasses; c++) {
      var z = intercept[c];
      final offset = c * vocabSize;
      sparseVector.forEach((featIdx, val) {
        z += weights[offset + featIdx] * val;
      });
      logits[c] = z;
      if (z > maxLogit) maxLogit = z;
    }

    final exps = Float64List(numClasses);
    var sumExp = 0.0;
    for (var c = 0; c < numClasses; c++) {
      final e = math.exp(logits[c] - maxLogit);
      exps[c] = e;
      sumExp += e;
    }

    final probs = <String, double>{};
    for (var c = 0; c < numClasses; c++) {
      probs[classes[c]] = sumExp > 0 ? exps[c] / sumExp : 1.0 / numClasses;
    }
    return probs;
  }
}

class RawClassificationResult {
  final String rawType;
  final double rawTypeConfidence;
  final Map<String, double> typeProbs;
  final String rawCategory;
  final double rawCategoryConfidence;
  final Map<String, double> categoryProbs;
  final int matchedFeatureCount;

  const RawClassificationResult({
    required this.rawType,
    required this.rawTypeConfidence,
    required this.typeProbs,
    required this.rawCategory,
    required this.rawCategoryConfidence,
    required this.categoryProbs,
    required this.matchedFeatureCount,
  });
}

class ClassificationResult {
  final String type;
  final String category;
  final double typeConfidence;
  final double categoryConfidence;
  final bool needsReview;
  final String predictionSource;
  final List<String> topCategorySuggestions;
  final int matchedFeatureCount;

  const ClassificationResult({
    required this.type,
    required this.category,
    required this.typeConfidence,
    required this.categoryConfidence,
    required this.needsReview,
    required this.predictionSource,
    required this.topCategorySuggestions,
    required this.matchedFeatureCount,
  });
}

/// Top-level helper suitable for Flutter `compute()` background isolate parsing.
TfidfClassifier parseTfidfModelInIsolate(String jsonStr) =>
    TfidfClassifier.fromJsonString(jsonStr);

class TfidfClassifier {
  static final RegExp _tokenRegex = RegExp(r'\w+', unicode: true);

  final Map<String, int> _vocab;
  final Float32List _idf;
  final LinearHead _typeHead;
  final LinearHead _categoryHead;
  final ModelMetadata metadata;

  TfidfClassifier._({
    required Map<String, int> vocab,
    required Float32List idf,
    required LinearHead typeHead,
    required LinearHead categoryHead,
    required this.metadata,
  })  : _vocab = vocab,
        _idf = idf,
        _typeHead = typeHead,
        _categoryHead = categoryHead;

  factory TfidfClassifier.fromJsonString(String jsonStr) {
    final bytes = utf8.encode(jsonStr).length;
    final map = jsonDecode(jsonStr) as Map<String, dynamic>;

    final vocabList = (map['vocab'] as List).cast<String>();
    final vocabSize = vocabList.length;
    final vocabMap = <String, int>{};
    for (var i = 0; i < vocabSize; i++) {
      vocabMap[vocabList[i]] = i;
    }

    final rawIdf = map['idf'] as List;
    final idf = Float32List(vocabSize);
    for (var i = 0; i < vocabSize; i++) {
      idf[i] = (rawIdf[i] as num).toDouble();
    }

    final typeHead = LinearHead.fromJson(
      map['type_classifier'] as Map<String, dynamic>,
      vocabSize,
    );
    final catHead = LinearHead.fromJson(
      map['category_classifier'] as Map<String, dynamic>,
      vocabSize,
    );

    final metaJson = map['metadata'] as Map<String, dynamic>;
    final metadata = ModelMetadata(
      version: map['version'] as String? ?? '1.0.0',
      createdAt: map['created_at'] as String? ?? '',
      datasetSize: (metaJson['dataset_size'] as num?)?.toInt() ?? 0,
      vocabSize: (metaJson['vocab_size'] as num?)?.toInt() ?? vocabSize,
      typeAccuracy: (metaJson['type_accuracy'] as num?)?.toDouble() ?? 0.0,
      typeF1Macro: (metaJson['type_f1_macro'] as num?)?.toDouble() ?? 0.0,
      categoryAccuracy:
          (metaJson['category_accuracy'] as num?)?.toDouble() ?? 0.0,
      categoryF1Macro:
          (metaJson['category_f1_macro'] as num?)?.toDouble() ?? 0.0,
      confidenceThreshold:
          (metaJson['confidence_threshold'] as num?)?.toDouble() ?? 0.55,
      fileSizeBytes: bytes,
    );

    return TfidfClassifier._(
      vocab: vocabMap,
      idf: idf,
      typeHead: typeHead,
      categoryHead: catHead,
      metadata: metadata,
    );
  }

  Map<int, double> vectorize(String normalizedText) {
    final lower = normalizedText.toLowerCase();
    final tokens = _tokenRegex
        .allMatches(lower)
        .map((m) => m.group(0)!)
        .toList(growable: false);

    if (tokens.isEmpty) return const {};

    final termCounts = <int, int>{};

    for (var i = 0; i < tokens.length; i++) {
      final idx = _vocab[tokens[i]];
      if (idx != null) {
        termCounts[idx] = (termCounts[idx] ?? 0) + 1;
      }
      if (i + 1 < tokens.length) {
        final bigram = '${tokens[i]} ${tokens[i + 1]}';
        final biIdx = _vocab[bigram];
        if (biIdx != null) {
          termCounts[biIdx] = (termCounts[biIdx] ?? 0) + 1;
        }
      }
    }

    if (termCounts.isEmpty) return const {};

    final raw = <int, double>{};
    var normSq = 0.0;
    termCounts.forEach((idx, tf) {
      final val = tf * _idf[idx];
      raw[idx] = val;
      normSq += val * val;
    });

    if (normSq <= 0.0) return const {};
    final norm = math.sqrt(normSq);
    final normalized = <int, double>{};
    raw.forEach((idx, val) {
      normalized[idx] = val / norm;
    });
    return normalized;
  }

  RawClassificationResult predictRaw(String normalizedText) {
    final sparseVec = vectorize(normalizedText);
    final typeProbs = _typeHead.predictProba(sparseVec);
    final catProbs = _categoryHead.predictProba(sparseVec);

    final topType = _argmax(typeProbs);
    final topCat = _argmax(catProbs);

    return RawClassificationResult(
      rawType: topType.key,
      rawTypeConfidence: topType.value,
      typeProbs: typeProbs,
      rawCategory: topCat.key,
      rawCategoryConfidence: topCat.value,
      categoryProbs: catProbs,
      matchedFeatureCount: sparseVec.length,
    );
  }

  ClassificationResult classify(String normalizedText) {
    final raw = predictRaw(normalizedText);
    final threshold = metadata.confidenceThreshold;

    if (raw.matchedFeatureCount == 0) {
      return ClassificationResult(
        type: TransactionTypes.expense,
        category: AppCategories.other,
        typeConfidence: 0.0,
        categoryConfidence: 0.0,
        needsReview: true,
        predictionSource: PredictionSources.mlModel,
        topCategorySuggestions: const [
          AppCategories.food,
          AppCategories.shopping,
          AppCategories.transport,
        ],
        matchedFeatureCount: 0,
      );
    }

    var finalType = raw.rawType;
    var finalCat = raw.rawCategory;
    var source = PredictionSources.mlModel;

    if (finalType == 'Tabungan') {
      finalType = TransactionTypes.expense;
      finalCat = _bestExpenseCategory(raw.categoryProbs);
      source = PredictionSources.ruleOverride;
    }

    if (finalType == TransactionTypes.income) {
      if (finalCat != AppCategories.income) {
        if (raw.rawCategoryConfidence >= 0.75 &&
            raw.rawTypeConfidence < threshold &&
            AppCategories.expenseCategories.contains(finalCat)) {
          finalType = TransactionTypes.expense;
          source = PredictionSources.ruleOverride;
        } else {
          finalCat = AppCategories.income;
          source = PredictionSources.ruleOverride;
        }
      }
    } else {
      if (finalCat == AppCategories.income || finalCat == 'Tabungan') {
        if (raw.rawCategoryConfidence >= 0.75 &&
            raw.rawTypeConfidence < threshold &&
            finalCat == AppCategories.income) {
          finalType = TransactionTypes.income;
          source = PredictionSources.ruleOverride;
        } else {
          finalCat = _bestExpenseCategory(raw.categoryProbs);
          source = PredictionSources.ruleOverride;
        }
      }
    }

    final minConf = math.min(raw.rawTypeConfidence, raw.rawCategoryConfidence);
    final needsReview = minConf < threshold || raw.rawType == 'Tabungan';

    final sortedCats = raw.categoryProbs.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final suggestions = sortedCats
        .map((e) => e.key)
        .where((c) => c != finalCat && c != 'Tabungan')
        .take(3)
        .toList();

    return ClassificationResult(
      type: finalType,
      category: finalCat,
      typeConfidence: raw.rawTypeConfidence,
      categoryConfidence: raw.rawCategoryConfidence,
      needsReview: needsReview,
      predictionSource: source,
      topCategorySuggestions: suggestions,
      matchedFeatureCount: raw.matchedFeatureCount,
    );
  }

  static MapEntry<String, double> _argmax(Map<String, double> probs) {
    late MapEntry<String, double> best;
    var first = true;
    for (final entry in probs.entries) {
      if (first || entry.value > best.value) {
        best = entry;
        first = false;
      }
    }
    return best;
  }

  static String _bestExpenseCategory(Map<String, double> catProbs) {
    String bestCat = AppCategories.other;
    var bestScore = -1.0;
    for (final cat in AppCategories.expenseCategories) {
      final score = catProbs[cat] ?? 0.0;
      if (score > bestScore) {
        bestScore = score;
        bestCat = cat;
      }
    }
    return bestCat;
  }
}
