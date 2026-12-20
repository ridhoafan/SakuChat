"""
Train SakuChat offline NLP models and export compressed JSON weights (< 500 KB):
  - Shared TfidfVectorizer(ngram_range=(1, 2), max_features=1800, norm="l2",
                           smooth_idf=True, sublinear_tf=False)
  - Head 1: LogisticRegression for Transaction Type (3 classes)
  - Head 2: LogisticRegression for Category (10 classes)

Outputs:
  - flutter_app/assets/nlp_model.json
  - ml/golden_test_cases.json (for Python <-> Dart parity unit tests)
"""

from __future__ import annotations

import csv
import json
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, classification_report, f1_score
from sklearn.model_selection import train_test_split

from generate_dataset import normalize_for_nlp

MAX_MODEL_BYTES = 500 * 1024  # 500 KB strict contract
MAX_FEATURES = 2600
DECIMAL_PLACES = 4
CONFIDENCE_THRESHOLD = 0.55

GOLDEN_INPUTS = [
    "es krim 4rb",
    "gajian 100k",
    "nabung beli laptop 250rb",
    "kopi 15rb",
    "parkir 2rb",
    "beli ayam geprek pedas 22rb",
    "isi bensin pertalite 30rb",
    "naik gojek ke kantor 18rb",
    "bayar token listrik pln 100rb",
    "bayar kos bulanan 1.2jt",
    "belanja indomaret sabun dan sampo 45rb",
    "nonton bioskop xxi 50rb",
    "beli obat flu di apotek 35rb",
    "print tugas dan fotokopi 12rb",
    "bayar laundry kiloan 25rb",
    "potong rambut barbershop 40rb",
    "dapat bonus proyek freelance 2jt",
    "cashback shopee 15rb",
    "sisihin buat dana darurat 300rb",
    "top up bibit reksadana 500rb",
    "nabung emas pegadaian 150rb",
    "bayar cicilan motor 800rb",
    "periksa dokter gigi 200rb",
    "daftar bootcamp kelas online 450rb",
]


def load_dataset(csv_path: Path) -> tuple[list[str], list[str], list[str]]:
    texts: list[str] = []
    types: list[str] = []
    categories: list[str] = []
    with csv_path.open("r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            clean = row["clean_text"].strip()
            if clean:
                texts.append(clean)
                types.append(row["type"].strip())
                categories.append(row["category"].strip())
    return texts, types, categories


def round_list(arr: np.ndarray, decimals: int = DECIMAL_PLACES) -> list[float]:
    return [round(float(x), decimals) for x in arr.tolist()]


def round_matrix(mat: np.ndarray, decimals: int = DECIMAL_PLACES) -> list[list[float]]:
    return [[round(float(x), decimals) for x in row] for row in mat.tolist()]


def main() -> None:
    ml_dir = Path(__file__).resolve().parent
    repo_root = ml_dir.parent
    csv_path = ml_dir / "dataset_id.csv"

    if not csv_path.exists():
        raise FileNotFoundError(
            f"{csv_path} not found. Run generate_dataset.py first."
        )

    texts, types, categories = load_dataset(csv_path)
    print(f"Loaded {len(texts)} samples from {csv_path}")

    # Stratified train/test split for honest evaluation
    (
        x_train_txt,
        x_test_txt,
        y_type_train,
        y_type_test,
        y_cat_train,
        y_cat_test,
    ) = train_test_split(
        texts,
        types,
        categories,
        test_size=0.2,
        random_state=42,
        stratify=categories,
    )

    eval_vectorizer = TfidfVectorizer(
        ngram_range=(1, 2),
        max_features=MAX_FEATURES,
        lowercase=True,
        norm="l2",
        use_idf=True,
        smooth_idf=True,
        sublinear_tf=False,
        token_pattern=r"(?u)\b\w+\b",
    )
    X_train = eval_vectorizer.fit_transform(x_train_txt)
    X_test = eval_vectorizer.transform(x_test_txt)

    eval_type_clf = LogisticRegression(
        alpha=0.25,
        max_iter=1000,
        class_weight="balanced",
        random_state=42,
    )
    eval_type_clf.fit(X_train, y_type_train)
    type_pred = eval_type_clf.predict(X_test)
    type_acc = accuracy_score(y_type_test, type_pred)
    type_f1 = f1_score(y_type_test, type_pred, average="macro")

    eval_cat_clf = LogisticRegression(
        alpha=0.2,
        max_iter=1000,
        class_weight="balanced",
        random_state=42,
    )
    eval_cat_clf.fit(X_train, y_cat_train)
    cat_pred = eval_cat_clf.predict(X_test)
    cat_acc = accuracy_score(y_cat_test, cat_pred)
    cat_f1 = f1_score(y_cat_test, cat_pred, average="macro")

    print("\n=== Evaluation (80/20 Stratified Holdout) ===")
    print(f"Type Classifier     -> Accuracy: {type_acc:.4f} | Macro-F1: {type_f1:.4f}")
    print(f"Category Classifier -> Accuracy: {cat_acc:.4f} | Macro-F1: {cat_f1:.4f}")
    print("\nCategory Classification Report:")
    print(classification_report(y_cat_test, cat_pred, digits=4))

    assert type_f1 >= 0.90, f"Type macro-F1 {type_f1:.4f} < 0.90 target!"
    assert cat_f1 >= 0.85, f"Category macro-F1 {cat_f1:.4f} < 0.85 target!"

    # Refit final production models on 100% of dataset for maximum offline vocabulary coverage
    final_vectorizer = TfidfVectorizer(
        ngram_range=(1, 2),
        max_features=MAX_FEATURES,
        lowercase=True,
        norm="l2",
        use_idf=True,
        smooth_idf=True,
        sublinear_tf=False,
        token_pattern=r"(?u)\b\w+\b",
    )
    X_all = final_vectorizer.fit_transform(texts)

    final_type_clf = LogisticRegression(
        alpha=0.25,
        max_iter=1000,
        class_weight="balanced",
        random_state=42,
    )
    final_type_clf.fit(X_all, types)

    final_cat_clf = LogisticRegression(
        alpha=0.2,
        max_iter=1000,
        class_weight="balanced",
        random_state=42,
    )
    final_cat_clf.fit(X_all, categories)

    # Order vocabulary strictly by feature index 0..V-1
    vocab_items = sorted(final_vectorizer.vocabulary_.items(), key=lambda kv: kv[1])
    vocab_list = [term for term, _ in vocab_items]
    idf_list = round_list(final_vectorizer.idf_)

    model_payload = {
        "version": "1.0.0",
        "created_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "preprocessing": {
            "lowercase": True,
            "token_pattern": r"\w+",
            "ngram_range": [1, 2],
            "norm": "l2",
            "smooth_idf": True,
            "sublinear_tf": False,
        },
        "vocab": vocab_list,
        "idf": idf_list,
        "type_classifier": {
            "classes": [str(c) for c in final_type_clf.classes_.tolist()],
            "intercept": round_list(final_type_clf.intercept_),
            "weights": round_matrix(final_type_clf.coef_),
        },
        "category_classifier": {
            "classes": [str(c) for c in final_cat_clf.classes_.tolist()],
            "intercept": round_list(final_cat_clf.intercept_),
            "weights": round_matrix(final_cat_clf.coef_),
        },
        "metadata": {
            "dataset_size": len(texts),
            "vocab_size": len(vocab_list),
            "type_accuracy": round(float(type_acc), 4),
            "type_f1_macro": round(float(type_f1), 4),
            "category_accuracy": round(float(cat_acc), 4),
            "category_f1_macro": round(float(cat_f1), 4),
            "confidence_threshold": CONFIDENCE_THRESHOLD,
        },
    }

    # Export compact JSON (no whitespace bloat)
    assets_dir = repo_root / "flutter_app" / "assets"
    assets_dir.mkdir(parents=True, exist_ok=True)
    model_path = assets_dir / "nlp_model.json"
    serialized = json.dumps(model_payload, ensure_ascii=False, separators=(",", ":"))
    model_path.write_text(serialized, encoding="utf-8")

    size_bytes = model_path.stat().st_size
    size_kb = size_bytes / 1024.0
    print(f"\nExported model -> {model_path} ({size_kb:.2f} KB)")
    assert size_bytes < MAX_MODEL_BYTES, (
        f"Model size {size_kb:.2f} KB exceeds 500 KB limit!"
    )

    # Export golden test cases for Python <-> Dart parity verification
    golden_cases = []
    for raw in GOLDEN_INPUTS:
        clean = normalize_for_nlp(raw)
        vec = final_vectorizer.transform([clean])
        type_probs = final_type_clf.predict_proba(vec)[0]
        cat_probs = final_cat_clf.predict_proba(vec)[0]
        pred_type = str(final_type_clf.classes_[int(np.argmax(type_probs))])
        pred_cat = str(final_cat_clf.classes_[int(np.argmax(cat_probs))])
        golden_cases.append(
            {
                "raw_text": raw,
                "clean_text": clean,
                "expected_type": pred_type,
                "expected_type_confidence": round(float(np.max(type_probs)), 6),
                "expected_type_probs": {
                    str(c): round(float(p), 6)
                    for c, p in zip(final_type_clf.classes_, type_probs)
                },
                "expected_category": pred_cat,
                "expected_category_confidence": round(float(np.max(cat_probs)), 6),
                "expected_category_probs": {
                    str(c): round(float(p), 6)
                    for c, p in zip(final_cat_clf.classes_, cat_probs)
                },
            }
        )

    golden_path = ml_dir / "golden_test_cases.json"
    golden_path.write_text(
        json.dumps(golden_cases, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"Exported {len(golden_cases)} golden parity test cases -> {golden_path}")

    print("\n=== Golden Sample Predictions ===")
    for gc in golden_cases[:10]:
        print(
            f"  {gc['raw_text']:<34} => "
            f"{gc['expected_type']:<11} ({gc['expected_type_confidence']:.2f}) | "
            f"{gc['expected_category']:<18} ({gc['expected_category_confidence']:.2f})"
        )


if __name__ == "__main__":
    main()
