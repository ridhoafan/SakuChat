# Spesifikasi Desain — SakuChat v1

> [!IMPORTANT]
> Dokumen ini adalah spesifikasi desain yang harus disetujui terlebih dahulu sebelum inisialisasi proyek, instalasi package (`scikit-learn`, `provider`, `sqflite`, dll.), atau penulisan kode dimulai.

---

## 1. Ringkasan Produk & Prinsip Arsitektur

**SakuChat** adalah aplikasi mobile & desktop pencatat keuangan pribadi serta tabungan (**100% Full Offline**) dengan pengalaman utama bergaya chat LLM. Pengguna cukup mengetik transaksi dalam bahasa Indonesia sehari-hari, lalu SakuChat memproses nominal, tanggal, jenis, kategori, hingga target tabungan secara lokal di perangkat dalam hitungan milidetik.

### Prinsip Inti
- **100% Offline & Privat**: Tidak ada API cloud, tidak ada internet permission untuk fitur inti, seluruh data tersimpan lokal di SQLite.
- **Chat-First Minimalis**: Layar utama adalah percakapan penuh dengan ringkasan saldo ringkas di header; halaman sekunder dibuka melalui pintasan AppBar.
- **Hybrid Intelligence + Self-Learning**: Menggabungkan parser deterministik (nominal & tanggal), kamus belajar mandiri (`user_dictionary`), dan inferensi ML murni di Dart (`TfidfVectorizer` + 2 `LogisticRegression` heads) tanpa plugin native ML berat.
- **Cross-Platform Ready**: Target utama Android & iOS (`sqflite`), sekaligus dapat dijalankan dan diuji penuh di Windows Desktop (`sqflite_common_ffi`).

### Struktur Direktori Target

```text
SakuChat/
├── ml/
│   ├── requirements.txt
│   ├── generate_dataset.py      # Generator dataset sintetis transaksi Indonesia
│   ├── train_and_export.py      # Training TF-IDF + 2 LogisticRegression & export JSON
│   ├── dataset_id.csv           # Dataset hasil generate (reproducible seed)
│   └── golden_test_cases.json   # Vektor uji paritas probabilitas Python <-> Dart
└── flutter_app/
    ├── assets/
    │   └── nlp_model.json       # Bobot model terkompresi (< 500 KB)
    ├── lib/
    │   ├── main.dart
    │   ├── core/                # Tema, formatter Rupiah, konstanta kategori
    │   ├── data/                # DatabaseHelper (SQLite/FFI) & repositories
    │   ├── domain/              # Models (Transaction, ChatMessage, SavingsGoal, DictEntry)
    │   ├── nlp/                 # Segmenter, AmountParser, DateParser, TfidfClassifier, GoalMatcher
    │   ├── providers/           # ChatProvider, FinanceProvider, SavingsProvider, DictionaryProvider
    │   └── ui/                  # ChatScreen, StatsHistoryScreen, SavingsGoalsScreen, SettingsScreen
    └── test/                    # Unit test parser, paritas ML, SQLite, & widget test
```

---

## 2. Spesifikasi Fitur v1

### 2.1 Daftar Jenis & Kategori Baku (10 Kategori)

| Jenis Transaksi (`type`) | Kategori (`category`) | Warna Semantik |
| :--- | :--- | :--- |
| **Pengeluaran** | `Makanan & Minuman`, `Transportasi`, `Belanja`, `Tagihan`, `Hiburan`, `Kesehatan`, `Pendidikan`, `Lainnya` | Merah / Coral |
| **Pemasukan** | `Pemasukan` | Hijau Emerald |
| **Tabungan** | `Tabungan` | Biru / Teal |

### 2.2 Rumus Saldo & Akuntansi (Tanpa Double-Count)

Saat user mencatat transaksi **Tabungan**, dana disisihkan dari Saldo Utama ke akumulasi Tabungan:

- $\text{Total Pemasukan} = \sum \text{amount} \text{ (type = Pemasukan)}$
- $\text{Total Pengeluaran} = \sum \text{amount} \text{ (type = Pengeluaran)}$
- $\text{Total Tabungan} = \sum \text{amount} \text{ (type = Tabungan)}$
- $\text{Saldo Utama (Tersedia)} = \text{Total Pemasukan} - \text{Total Pengeluaran} - \text{Total Tabungan}$
- $\text{Total Aset} = \text{Saldo Utama} + \text{Total Tabungan}$

Progress tiap **Target Tabungan (Celengan)** dihitung langsung dari agregasi `SUM(amount)` transaksi bertipe `Tabungan` yang terhubung ke `savings_goal_id` tersebut (*single source of truth*), sehingga selalu sinkron jika transaksi diedit atau dihapus.

### 2.3 Parsing Bahasa Indonesia Sehari-hari

1. **Multi-Transaksi dalam 1 Pesan**:
   - Pesan dipecah berdasarkan baris baru (`\n`), koma (`,`), titik koma (`;`), atau penghubung (`+`, `dan`, `sama`) **hanya apabila** setiap potongan memiliki nominal valid.
   - Contoh valid multi-item: `"kopi 15rb, parkir 2rb"` → 2 transaksi terpisah dalam 1 balasan bot.
   - Contoh tetap 1 item: `"beli makan dan minum 25rb"` → 1 transaksi (`25.000`), `"gajian 1,5jt"` → 1 transaksi (`1.500.000`).

2. **Parser Nominal Deterministik (Regex)**:
   - Mendukung awalan opsional `Rp` / `Rp.` dan pemisah ribuan titik/koma.
   - Satuan pengali:
     - `rb`, `ribu`, `k` → $\times 1.000$ (termasuk desimal: `2.5rb`, `2,5k` → `2.500`)
     - `jt`, `juta` → $\times 1.000.000$ (termasuk desimal: `1.5jt`, `1,5 juta` → `1.500.000`)
   - Angka penuh: `4000`, `4.000`, `150.000`, `Rp 25.000`.
   - Slang populer Indonesia (opsional, deterministik): `goceng` (`5.000`), `ceban` (`10.000`), `noban`/`goban` (`20.000`/`50.000`), `gocap` (`50.000`), `cepek` (`100.000`).
   - Setelah nominal diekstrak, token nominal dibuang untuk menghasilkan `cleanText` (deskripsi transaksi & input classifier).

3. **Parser Tanggal Natural Sederhana**:
   - `"hari ini"`, `"tadi"`, `"barusan"` → offset `0` hari.
   - `"kemarin"` → `-1` hari.
   - `"kemarin lusa"` → `-2` hari.
   - `"<N> hari lalu"` (mis. `"3 hari lalu"`) → `-N` hari.
   - `"besok"` → `+1` hari, `"lusa"` → `+2` hari.
   - Default jika tidak disebutkan: tanggal saat pesan dikirim.

4. **Auto-Matching Target Tabungan (Celengan)**:
   - Jika transaksi terklasifikasi sebagai `Tabungan`, kata pemicu umum (`nabung`, `tabung`, `menabung`, `celengan`, `sisihin`, `sisihkan`, `buat`, `untuk`, `ke`) dibersihkan dari `cleanText`.
   - Sisa frasa dicocokkan terhadap `normalized_name` dari seluruh target tabungan yang aktif (`is_archived = 0`) menggunakan *exact match*, *substring containment*, dan *token overlap* (Jaccard $\ge 0.5$).
   - Contoh: `"nabung beli laptop 250rb"` → sisa `"beli laptop"` → otomatis tertaut ke goal `"Beli Laptop"`. Jika tidak ada goal yang cocok → masuk ke **Tabungan Umum** (`savings_goal_id = NULL`) dan kartu chat menyediakan tombol 1-tap untuk memilih goal.

5. **Langsung Simpan, Confidence Rendah & Perintah Cepat Offline**:
   - **Ada nominal valid**: langsung simpan ke SQLite dan tampilkan kartu transaksi di balasan chat.
     - Jika $\min(\text{typeConfidence}, \text{categoryConfidence}) < 0.55$ atau seluruh token *out-of-vocabulary* (OOV) dan tidak ada di `user_dictionary`, transaksi ditandai `needs_review = 1`: kartu menampilkan badge **"Perlu cek?"** beserta 3 *quick-chip* kategori alternatif untuk koreksi 1-tap.
   - **Tidak ada nominal** (perintah cepat offline):
     - `"saldo"` / `"cek saldo"` → bot membalas kartu ringkasan Saldo Utama, Total Tabungan, dan Total Aset.
     - `"rekap"` / `"rekap hari ini"` / `"rekap bulan ini"` → bot membalas ringkasan cashflow & top 3 kategori pengeluaran.
     - `"tabungan"` / `"celengan"` / `"target"` → bot membalas ringkasan progress seluruh target tabungan aktif.
     - Input lain tanpa nominal → bot membalas panduan singkat cara pencatatan beserta *suggestion chips* contoh.

6. **Self-Learning (`user_dictionary`)**:
   - Saat user mengoreksi Jenis, Kategori, atau Goal pada kartu transaksi (via quick-chip atau `EditTransactionSheet`), frasa bersih `normalized_text` otomatis di-*upsert* ke tabel `user_dictionary` (`usage_count++`).
   - Pada input berikutnya dengan frasa tersebut, SakuChat memprioritaskan `user_dictionary` (confidence `1.0`) sebelum memanggil model ML.

---

## 3. Skema Database SQLite (`sakuchat.db`, v1)

Semua koneksi mengaktifkan `PRAGMA foreign_keys = ON;`. Waktu disimpan sebagai Unix epoch milliseconds (`INTEGER`) agar cepat di-query dan diurutkan.

```mermaid
erDiagram
    chat_messages ||--o{ transactions : "bot_message_id"
    chat_messages ||--o{ transactions : "user_message_id"
    savings_goals ||--o{ transactions : "savings_goal_id"
    savings_goals ||--o{ user_dictionary : "savings_goal_id"

    chat_messages {
        INTEGER id PK
        TEXT sender "user | bot"
        TEXT message_type "text | transaction_card | summary | help"
        TEXT text_content
        TEXT metadata_json "nullable"
        INTEGER created_at
    }

    savings_goals {
        INTEGER id PK
        TEXT name
        TEXT normalized_name
        INTEGER target_amount
        TEXT icon
        TEXT color_hex
        INTEGER deadline "nullable"
        INTEGER is_archived "0 | 1"
        INTEGER created_at
        INTEGER updated_at
    }

    transactions {
        INTEGER id PK
        INTEGER user_message_id FK "nullable"
        INTEGER bot_message_id FK "nullable"
        TEXT raw_text
        TEXT normalized_text
        TEXT note
        TEXT type "Pengeluaran | Pemasukan | Tabungan"
        TEXT category
        INTEGER amount
        INTEGER savings_goal_id FK "nullable"
        INTEGER transaction_date
        TEXT prediction_source "user_dictionary | ml_model | rule_override | user_corrected"
        REAL type_confidence
        REAL category_confidence
        INTEGER needs_review "0 | 1"
        INTEGER created_at
        INTEGER updated_at
    }

    user_dictionary {
        INTEGER id PK
        TEXT phrase UK
        TEXT type
        TEXT category
        INTEGER savings_goal_id FK "nullable"
        INTEGER usage_count
        INTEGER created_at
        INTEGER updated_at
    }
```

### Detail Tabel & Index

1. **`chat_messages`**:
   - Menyimpan bubble percakapan user dan balasan bot.
   - Satu pesan user yang berisi multi-transaksi menghasilkan 1 `bot_message` bertipe `'transaction_card'` yang menjadi induk (`bot_message_id`) bagi seluruh transaksi yang terbentuk dari pesan tersebut.
2. **`savings_goals`**:
   - `normalized_name`: versi lowercase bersih dari `name` untuk auto-matching cepat.
   - Jika goal dihapus, `ON DELETE SET NULL` memindahkan transaksi terkait ke Tabungan Umum tanpa menghilangkan histori uang.
3. **`transactions`**:
   - `amount`: `INTEGER` positif dalam Rupiah (tanpa floating point agar tidak ada galat pembulatan).
   - `user_message_id` & `bot_message_id`: `ON DELETE SET NULL` sehingga menghapus riwayat chat tidak menghapus data keuangan (kecuali user memilih reset penuh).
4. **`user_dictionary`**:
   - `phrase`: `TEXT UNIQUE NOT NULL` (frasa bersih hasil normalisasi).
   - `savings_goal_id`: opsional, mengingat target tabungan jika user pernah mengoreksi frasa tabungan ke goal tertentu.
5. **Indexes**:
   - `idx_transactions_date ON transactions(transaction_date DESC)`
   - `idx_transactions_type_date ON transactions(type, transaction_date DESC)`
   - `idx_transactions_bot_msg ON transactions(bot_message_id)`
   - `idx_transactions_goal ON transactions(savings_goal_id)`
   - `idx_user_dictionary_phrase ON user_dictionary(phrase)` (UNIQUE)

---

## 4. Arsitektur NLP & Kontrak `assets/nlp_model.json`

### 4.1 Alur Inferensi Hybrid di Dart

```mermaid
flowchart TD
    A["Input User di Chat"] --> B["Multi-Transaction Segmenter"]
    B --> C["Extract Tanggal & Nominal (Regex)"]
    C --> D{"Ada Nominal?"}
    D -- Tidak --> E["Offline Command Handler (saldo/rekap/target/help)"]
    D -- Ya --> F["Normalisasi cleanText"]
    F --> G{"Match di user_dictionary?"}
    G -- Ya --> H["Gunakan Label Kamus (conf = 1.0)"]
    G -- Tidak --> I["Bangun Sparse TF-IDF Vector (1,2)-gram"]
    I --> J["Head 1: Type LogisticRegression (3 kelas)"]
    I --> K["Head 2: Category LogisticRegression (10 kelas)"]
    J --> L["Consistency Guardrail & Confidence Check"]
    K --> L
    H --> M{"type == Tabungan?"}
    L --> M
    M -- Ya --> N["Auto-Match Savings Goal"]
    M -- Tidak --> O["Simpan Transaksi ke SQLite"]
    N --> O
    O --> P["Render Transaction Card di Chat"]
```

### 4.2 Strategi 2 Classifier Terpisah dengan Shared TF-IDF (< 500 KB)

Untuk memenuhi kebutuhan **2 classifier independen** (`type` dan `category`) sekaligus menjaga ukuran aset sangat ringan (< 500 KB) dan inferensi ultra-cepat:

- **Shared Vectorizer**: 1 `TfidfVectorizer(ngram_range=(1, 2), max_features=1800, lowercase=True, norm="l2", use_idf=True, smooth_idf=True, sublinear_tf=False, token_pattern=r"(?u)\b\w+\b")`.
- **Head 1 (`type_classifier`)**: `LogisticRegression` 3 kelas (`["Pemasukan", "Pengeluaran", "Tabungan"]`).
- **Head 2 (`category_classifier`)**: `LogisticRegression` 10 kelas (`["Belanja", "Hiburan", "Kesehatan", "Lainnya", "Makanan & Minuman", "Pemasukan", "Pendidikan", "Tabungan", "Tagihan", "Transportasi"]`).
- **Estimasi Ukuran JSON**:
  - `vocab` (array string, 1.800 fitur) ≈ 22 KB
  - `idf` (1.800 float, 4 desimal) ≈ 13 KB
  - `type_classifier.weights` (3 × 1.800, 4 desimal) ≈ 40 KB
  - `category_classifier.weights` (10 × 1.800, 4 desimal) ≈ 135 KB
  - **Total estimasi**: **~210–260 KB** (jauh di bawah batas **500 KB**).

### 4.3 Skema JSON `assets/nlp_model.json`

```json
{
  "version": "1.0.0",
  "created_at": "2026-12-17T00:00:00Z",
  "preprocessing": {
    "lowercase": true,
    "token_pattern": "\\w+",
    "ngram_range": [1, 2],
    "norm": "l2",
    "smooth_idf": true,
    "sublinear_tf": false
  },
  "vocab": ["ayam", "ayam geprek", "bensin", "es", "es krim", "gajian", "nabung"],
  "idf": [4.1234, 5.2011, 3.8902, 3.4510, 4.9821, 3.1120, 2.9845],
  "type_classifier": {
    "classes": ["Pemasukan", "Pengeluaran", "Tabungan"],
    "intercept": [-0.4123, 0.8912, -0.4789],
    "weights": [
      [0.0123, -0.1045, ...],
      [0.4512, 0.6123, ...],
      [-0.4635, -0.5078, ...]
    ]
  },
  "category_classifier": {
    "classes": [
      "Belanja", "Hiburan", "Kesehatan", "Lainnya",
      "Makanan & Minuman", "Pemasukan", "Pendidikan",
      "Tabungan", "Tagihan", "Transportasi"
    ],
    "intercept": [0.012, -0.114, ...],
    "weights": [
      [0.0012, -0.0234, ...],
      ...
    ]
  },
  "metadata": {
    "dataset_size": 2400,
    "vocab_size": 1800,
    "type_f1_macro": 0.96,
    "category_f1_macro": 0.93,
    "confidence_threshold": 0.55
  }
}
```

### 4.4 Aturan Paritas & Consistency Guardrail

1. **Rumus Inferensi Exact di Dart**:
   - Tokenisasi dengan regex `RegExp(r'\w+', unicode: true)` setelah `toLowerCase()`.
   - Bangun unigram & bigram; hitung term frequency $\text{tf}(t)$ untuk fitur yang ada di `vocabMap`.
   - Hitung $\text{raw}[i] = \text{tf}(t_i) \cdot \text{idf}[i]$, lalu normalisasi L2: $x_i = \text{raw}[i] / \|\text{raw}\|_2$.
   - Untuk tiap head: $z_c = \text{intercept}[c] + \sum_{i \in \text{nonzero}} W_{c,i} \cdot x_i$, lalu softmax dengan stabilisasi $z_c - \max(z)$.
2. **Consistency Guardrail** (menyelaraskan 2 head bila terjadi konflik):
   - Jika `predType == "Pemasukan"` dan `typeConf >= categoryConf` → `finalCategory = "Pemasukan"`.
   - Jika `predType == "Tabungan"` dan `typeConf >= categoryConf` → `finalCategory = "Tabungan"`.
   - Jika `predType == "Pengeluaran"` tetapi `predCategory` adalah `"Pemasukan"` atau `"Tabungan"`:
     - Jika `categoryConf >= 0.75` dan `typeConf < 0.55` → selaraskan `finalType` mengikuti `predCategory`.
     - Selain itu → pilih kategori pengeluaran dengan probabilitas tertinggi berikutnya dari `category_classifier` (atau fallback `"Lainnya"`).
   - `needs_review = true` jika $\min(\text{typeConf}, \text{categoryConf}) < 0.55$ atau jumlah fitur cocok di `vocab == 0`.
3. **Golden Parity Test**:
   - `ml/train_and_export.py` menghasilkan `ml/golden_test_cases.json` berisi minimal 20 contoh kalimat beserta probabilitas & prediksi eksak scikit-learn.
   - Unit test Dart memuat `nlp_model.json` dan memverifikasi selisih probabilitas Dart vs Python $< 10^{-3}$ pada seluruh kasus uji.

---

## 5. Alur Layar Utama (Chat-First Minimalis)

```mermaid
flowchart LR
    CHAT["ChatScreen (Layar Utama)"] --> STATS["StatsHistoryScreen (Statistik & Riwayat)"]
    CHAT --> GOALS["SavingsGoalsScreen (Target Tabungan / Celengan)"]
    CHAT --> SETTINGS["SettingsDictionaryScreen (Kamus Mandiri & Info Model)"]
    CHAT --> EDIT["EditTransactionSheet (Bottom Sheet Koreksi)"]
    STATS --> EDIT
    GOALS --> GOAL_DETAIL["GoalDetailSheet / Riwayat Setoran Goal"]
```

### 5.1 `ChatScreen` (Layar Utama)
- **AppBar**:
  - Kiri: Logo/Judul **SakuChat** + indikator halus `Offline`.
  - Kanan: 3 ikon pintasan — **Statistik & Riwayat**, **Celengan / Target**, dan **Pengaturan & Kamus**.
- **Compact Balance Strip** (tepat di bawah AppBar):
  - Menampilkan **Saldo Utama** (`Rp...`) dan **Total Tabungan** (`Rp...`) dalam 1 baris bersih.
  - Dapat diketuk untuk *expand* ringkasan bulan berjalan (Pemasukan, Pengeluaran, Tabungan).
- **Timeline Chat**:
  - Bubble kanan (User): pesan asli + timestamp.
  - Bubble kiri (SakuChat):
    - Untuk transaksi: **Transaction Card** (atau daftar kartu untuk multi-transaksi) yang menampilkan badge Jenis, Kategori, Nominal besar, Catatan, Tanggal (ditampilkan bila bukan hari ini), chip Target Tabungan (bila jenis = Tabungan), label sumber (`AI Offline` / `Kamus Anda`), serta tombol **Ubah**.
    - Bila `needs_review == true`: muncul indikator **"Perlu cek?"** + 3 *quick-chip* kategori alternatif untuk koreksi 1-tap langsung di chat.
- **Input Bar (Bawah)**:
  - Kolom teks dengan hint contoh (`"es krim 4rb, gajian 100k, nabung laptop 250rb..."`) + tombol Kirim.
  - Saat percakapan masih kosong (*welcome state*), tampilkan sapaan offline & *quick-try chips* agar user langsung merasakan alur chat.

### 5.2 `EditTransactionSheet` (Koreksi & Self-Learning)
- Segmented selector Jenis (`Pengeluaran` | `Pemasukan` | `Tabungan`).
- Pilihan Kategori (otomatis menyesuaikan Jenis yang dipilih).
- Input Nominal (format angka), Catatan, dan DatePicker Tanggal Transaksi.
- Dropdown Target Tabungan (muncul saat Jenis = `Tabungan`, dengan opsi `Tabungan Umum` atau goal aktif).
- Switch **"Pelajari frasa ini ke Kamus Mandiri"** (otomatis aktif saat Jenis/Kategori berubah).
- Tombol **Simpan Perubahan** & **Hapus Transaksi** (dengan konfirmasi).

### 5.3 `StatsHistoryScreen`
- Menggunakan 2 tab internal: **Statistik** dan **Riwayat**.
- **Tab Statistik**: pemilih bulan (`< Des 2026 >`), kartu ringkasan Pemasukan / Pengeluaran / Tabungan / Saldo Bersih, dan grafik proporsi kategori pengeluaran (*custom painted* ringan, tanpa dependensi eksternal berat).
- **Tab Riwayat**: search bar catatan/teks asli, filter chip Jenis (`Semua`, `Pengeluaran`, `Pemasukan`, `Tabungan`), filter Kategori, daftar transaksi terurut terbaru, ketuk item untuk membuka `EditTransactionSheet`.

### 5.4 `SavingsGoalsScreen`
- Header ringkasan Total Tabungan & saldo Tabungan Umum (belum dialokasikan).
- Daftar kartu Target Tabungan: nama, progress bar visual, nominal terkumpul / target, persentase, dan sisa target.
- FAB `+ Target Baru` untuk membuat celengan (Nama, Target Nominal, Ikon, Warna).
- Ketuk kartu goal untuk melihat histori setoran goal tersebut, edit target, atau arsip/hapus goal.

### 5.5 `SettingsDictionaryScreen`
- **Kamus Belajar Mandiri (`user_dictionary`)**: daftar seluruh frasa yang dipelajari aplikasi, label Jenis | Kategori | Goal, hitungan pemakaian, tombol tambah aturan manual, edit, dan hapus.
- **Informasi Model Offline**: versi `nlp_model.json`, jumlah fitur TF-IDF, ukuran file, dan metrik evaluasi training.
- **Manajemen Data Lokal**: bersihkan riwayat tampilan chat (data transaksi tetap aman) atau reset seluruh database (konfirmasi ganda).

---

## 6. Rencana Pengujian & Kriteria Selesai

1. **Pipeline ML (`ml/`)**:
   - Dataset sintetis Bahasa Indonesia (baku, slang, singkatan, typo ringan) $\ge 2.000$ baris yang seimbang di 3 jenis & 10 kategori.
   - Evaluasi train/test split dengan target *macro-F1* $\ge 0.90$ untuk Jenis dan $\ge 0.85$ untuk Kategori.
   - Verifikasi otomatis ukuran `flutter_app/assets/nlp_model.json` $< 500\text{ KB}$.
2. **Unit Test & Widget Test (`flutter_app/test/`)**:
   - **Parser Tests**: nominal (`4rb`, `100k`, `1,5jt`, `Rp 25.000`, `goceng`), multi-transaksi (`"kopi 15rb, parkir 2rb"`, `"makan dan minum 25rb"`), tanggal (`kemarin`, `3 hari lalu`, `lusa`).
   - **ML Parity Tests**: perbandingan output Dart `TfidfClassifier` terhadap `ml/golden_test_cases.json` (toleransi probabilitas $< 10^{-3}$).
   - **Database & Self-Learning Tests** (via `sqflite_common_ffi` in-memory): CRUD transaksi, rumus saldo, auto-matching goal, upsert & override `user_dictionary`.
   - **Widget Tests**: kirim pesan di `ChatScreen` → kartu transaksi tampil → koreksi kategori → kirim frasa yang sama → otomatis memakai `user_dictionary`.
3. **Verifikasi Build & Run**:
   - `flutter analyze` bersih tanpa error.
   - `flutter test` lulus 100%.
   - Verifikasi kompilasi target Windows (`flutter build windows` atau run) & kesiapan Android (`flutter build apk --debug` bila Android SDK tersedia).
