<div align="center">

<img src="flutter_app/assets/icon/sakuchat_icon.png" alt="SakuChat Icon" width="110" />

# SakuChat

**Catat Total Duit & Pengeluaran Secepat Chat — 100% Full Offline**

Aplikasi pencatat keuangan pribadi bergaya chat LLM untuk Bahasa Indonesia sehari-hari. Tanpa login, tanpa cloud, super ringan (`~8,5 MB`), dengan **Auto-Scan Struk QRIS**, **AI Offline Self-Learning**, dan **Update Langsung di Dalam Aplikasi**.

[![Latest Release](https://img.shields.io/github/v/release/ridhoafan/SakuChat?color=0F766E&label=Download%20APK&logo=android&logoColor=white&style=for-the-badge)](https://github.com/ridhoafan/SakuChat/releases/latest)
[![Build Status](https://img.shields.io/github/actions/workflow/status/ridhoafan/SakuChat/release-android.yml?style=for-the-badge&label=Android%20CI)](https://github.com/ridhoafan/SakuChat/actions)
[![100% Offline](https://img.shields.io/badge/Privacy-100%25%20Offline-059669?style=for-the-badge&logo=sqlite&logoColor=white)](#arsitektur-offline--privasi)
[![Flutter](https://img.shields.io/badge/Flutter-3.29-0284C7?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)

<br />

👉 **[Download SakuChat APK Terbaru (Android)](https://github.com/ridhoafan/SakuChat/releases/latest)** 👈
<sub>Pilih <code>arm64-v8a.apk</code> (~8,5 MB) untuk hampir semua HP Android modern, atau <code>universal.apk</code> untuk semua perangkat.</sub>

</div>

---

## Tampilan Aplikasi (Light & OLED Dark Mode)

<div align="center">

| Chat — Light Mode | Chat — OLED Dark Mode | Dashboard — Light Mode | Dashboard — OLED Dark Mode |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/chat_light.png" alt="Chat Light Mode" width="210" /> | <img src="docs/screenshots/chat_dark.png" alt="Chat Dark Mode" width="210" /> | <img src="docs/screenshots/dashboard_light.png" alt="Dashboard Light Mode" width="210" /> | <img src="docs/screenshots/dashboard_dark.png" alt="Dashboard Dark Mode" width="210" /> |

</div>

---

## Fitur Utama

### 💬 Catat Keuangan Semudah Chat
Cukup ketik dalam bahasa Indonesia sehari-hari — SakuChat otomatis memahami nominal, tanggal, jenis, dan kategorinya:
- `es krim 4rb` → **Pengeluaran** · Makanan & Minuman · `-Rp4.000`
- `kopi 10k lewat bca` → **Pengeluaran** · Makanan & Minuman · `-Rp10.000`
- `gajian setengah juta` → **Pemasukan** · Pemasukan · `+Rp500.000`
- `tgl 5 kopi 15rb, parkir 2rb` → **Multi-transaksi sekaligus** dalam 1 pesan!
- Perintah cepat offline (tombol petir ⚡): `saldo`, `rekap`, `budget`, `batal` (`undo`).

### 📸 Share Struk QRIS & Transfer → Otomatis Tercatat (100% Aman dengan Aplikasi Bank)
Baru selesai bayar QRIS di **BCA Mobile / myBCA, Livin' Mandiri, GoPay, DANA, OVO, ShopeePay, BRImo, SeaBank, atau Jago**?
1. Tekan tombol **Share / Bagikan** resmi di aplikasi bank/e-wallet.
2. Pilih **SakuChat** dari Share Sheet Android.
3. SakuChat memindai struk secara **on-device / offline** (Google Play Services ML Kit OCR, ~150 KB overhead), mengekstrak **Total Bayar** & **Nama Merchant**, mengklasifikasikan kategori otomatis, dan langsung mencatatnya ke Chat + tombol **Undo** & **Ubah**.

> **Aman 100% dengan semua m-banking**: Menggunakan Android Share Sheet standar (`ACTION_SEND`) — **tidak** meminta Accessibility Service, Notification Listener, maupun akses seluruh galeri.

### 📊 Dashboard Total Duit & Spend
- **Hero Card Total Duit** dengan rasio cashflow (Masuk vs Spend) dan perbandingan `%` bulan lalu.
- **3 KPI Cepat**: Spend Hari Ini, Rata-rata / Hari, dan Jumlah Transaksi.
- **Grafik Tren 6 Bulan** + **Donut Chart Kategori** (ketuk kategori untuk memfilter riwayat instan).
- **Riwayat Terkelompok per Tanggal** lengkap dengan subtotal bersih harian, pencarian teks (mis. cari `bca`), dan filter kategori.

### 🧠 AI Offline + Kamus Belajar Mandiri (`user_dictionary`)
- Inferensi `TfidfVectorizer(ngram_range=(1, 2))` + 2 `LogisticRegression` heads (`Float32List` datar) berjalan **murni di Dart tanpa cloud API** dalam **`~0,09 ms`**.
- **Self-Learning**: Koreksi 1-tap pada kartu transaksi otomatis melatih `user_dictionary` lokal sehingga frasa tersebut 100% akurat di input selanjutnya.

### 🔄 Update Langsung di Dalam Aplikasi + Backup Offline
- **In-App Updater**: Cek rilis terbaru dari GitHub Releases langsung dari menu *Pengaturan → Update Aplikasi* (atau cek senyap max 1x/hari saat ada internet), unduh APK dengan progress bar, dan install langsung — **data SQLite tetap aman**.
- **Anggaran Bulanan (Budget)** dengan peringatan otomatis di chat saat terpakai 80% / 100%.
- **Transaksi Rutin (Recurring)** dengan konfirmasi 1-tap di atas chat.
- **Kategori Custom**, **Dark Mode (Sistem / Terang / Gelap)**, serta **Backup/Restore JSON & Export CSV** siap buka di Excel.

---

## Performa & Benchmark Model Offline

| Metrik | Hasil |
| :--- | :--- |
| **Ukuran APK (`arm64-v8a`)** | **~8,5 MB** (termasuk AI offline + Share QRIS OCR + In-App Updater) |
| **Ukuran Model `nlp_model.json`** | **305,39 KB** (`< 500 KB`, 2.600 fitur n-gram) |
| **Dataset Latih Bahasa Indonesia** | **4.208 sampel** seimbang (10 kategori) |
| **Akurasi / Macro-F1 Jenis** | **99,29% / 98,64%** (Holdout 80/20) |
| **Akurasi / Macro-F1 Kategori** | **98,22% / 98,27%** (Holdout 80/20) |
| **Rata-rata Latensi Inferensi** | **0,091 ms / pesan** |
| **Startup** | Non-blocking Frame 1 + parsing model di background Isolate + SQLite WAL |

---

## Arsitektur Proyek

```text
SakuChat/
├── .github/workflows/
│   └── release-android.yml   # CI: analyze, test, build split & universal APK -> GitHub Releases
├── ml/
│   ├── generate_dataset.py   # Generator 4.208 kalimat transaksi Indonesia
│   ├── train_and_export.py   # Training TF-IDF + LogisticRegression -> nlp_model.json
│   └── golden_test_cases.json
├── flutter_app/
│   ├── assets/nlp_model.json
│   ├── android/              # Native Share Sheet (ACTION_SEND), ML Kit OCR, FileProvider Installer
│   ├── lib/
│   │   ├── core/             # Tema Impeccable (Light + OLED Dark), formatter Rupiah & tanggal
│   │   ├── data/             # SQLite WAL + migrasi v1->v2 + Backup JSON/CSV
│   │   ├── domain/           # Models
│   │   ├── nlp/              # Parser nominal/tanggal/QRIS + TF-IDF Float32List Dart
│   │   ├── providers/        # State management lazy-loaded
│   │   ├── services/         # NativeBridge & In-App Updater (dart:io HttpClient)
│   │   └── ui/               # ChatScreen, DashboardScreen, Budgets, Recurring, Settings
│   └── test/                 # 30 unit, parity Python<->Dart, disk SQLite, QRIS, & widget tests
└── docs/
    ├── DEPLOY_GUIDE.md
    └── screenshots/
```

---

## Pengembangan Lokal

### 1. Menjalankan Aplikasi Flutter
```bash
cd flutter_app
flutter pub get
flutter test          # Jalankan 30 unit, parity ML, QRIS, & widget tests
flutter run           # Jalankan di Android / Windows
```

### 2. Melatih Ulang Model ML (Opsional)
```bash
python -m venv ml/.venv
ml/.venv/Scripts/pip install -r ml/requirements.txt
python ml/generate_dataset.py
ml/.venv/Scripts/python ml/train_and_export.py
```

### 3. Merilis Versi Baru ke HP Pengguna
Lihat panduan lengkap di [docs/DEPLOY_GUIDE.md](docs/DEPLOY_GUIDE.md). Cukup push tag baru (mis. `v1.1.0`) — GitHub Actions otomatis mem-build APK dan aplikasi di HP langsung mendeteksi update!
