# Panduan Deploy & Auto-Update SakuChat (GitHub Releases)

Dengan workflow [`.github/workflows/release-android.yml`](../.github/workflows/release-android.yml), setiap kali Anda merilis tag versi baru (atau menekan **Run workflow** dari HP), GitHub Actions otomatis:
1. Menjalankan `flutter analyze` & `flutter test`
2. Mem-build APK ringan (`arm64-v8a` & `universal`)
3. Mem-publish ke **GitHub Releases** agar bisa didownload siapa saja dan di-update 1-tap lewat **Obtainium**.

---

## Langkah 1 — Buat Release Keystore Permanen (Cukup 1x Seumur Hidup)

> Penting: Keystore yang sama memastikan update berikutnya bisa **menimpa aplikasi lama tanpa menghapus data SQLite** di HP. **Jangan pernah meng-upload file `.jks` ke GitHub!**

Jalankan di PowerShell (gunakan `keytool` dari JDK Anda):

```powershell
keytool -genkey -v -keystore "$HOME\sakuchat-upload-keystore.jks" `
  -keyalg RSA -keysize 2048 -validity 10000 -alias sakuchat
```

Lalu salin versi Base64-nya ke clipboard untuk GitHub Secret:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\sakuchat-upload-keystore.jks")) | Set-Clipboard
```

*(Simpan file `.jks` dan password-nya di tempat aman, mis. Google Drive pribadi / Password Manager.)*

---

## Langkah 2 — Buat Repository GitHub & Push Kode

1. Buat repo baru di GitHub bernama `SakuChat` (pilih **Public** agar orang lain bisa download APK dari halaman Releases).
2. Di folder root `d:\Ridho kerja\SakuChat`, jalankan:

```powershell
git add .
git commit -m "feat: initial SakuChat release with icon and CI workflow"
git branch -M main
git remote add origin https://github.com/USERNAME_KAMU/SakuChat.git
git push -u origin main
```

---

## Langkah 3 — Isi 4 GitHub Secrets

Buka repo GitHub → **Settings → Secrets and variables → Actions → New repository secret**, lalu tambahkan:

| Nama Secret | Isi |
| :--- | :--- |
| `KEYSTORE_BASE64` | Hasil Base64 dari clipboard di Langkah 1 |
| `KEYSTORE_PASSWORD` | Password keystore saat dibuat |
| `KEY_ALIAS` | `sakuchat` |
| `KEY_PASSWORD` | Password key saat dibuat (biasanya sama dengan keystore password) |

---

## Langkah 4 — Publish Rilis Pertama (v1.0.0)

Pilih salah satu:
- **Dari terminal**:
  ```powershell
  git tag v1.0.0
  git push origin v1.0.0
  ```
- **Atau langsung dari HP / Browser**: buka tab **Actions → Release Android APK → Run workflow**, isi `tag_name: v1.0.0`, klik **Run workflow**.

Tunggu ~3–5 menit. APK akan muncul di halaman **Releases** (`https://github.com/USERNAME_KAMU/SakuChat/releases`).

---

## Langkah 5 — Auto-Update 1-Tap di HP (Pakai Obtainium)

1. Install **Obtainium** di Android (tersedia di GitHub / F-Droid).
2. Ketuk **`+ Add App`**.
3. Masukkan URL repo GitHub Anda: `https://github.com/USERNAME_KAMU/SakuChat`
4. Pada bagian *Filter APKs by regular expression* (opsional, disarankan), isi:
   ```text
   arm64-v8a\.apk$
   ```
5. Ketuk **Add → Install**.

Setiap kali ada rilis baru (`v1.0.1`, `v1.1.0`, dst.), Obtainium otomatis memberi notifikasi dan Anda cukup **1-tap Update** tanpa kehilangan data SQLite!
