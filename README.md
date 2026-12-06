# JTE Mart POS — Handoff Progres

Dokumen ini menjadi titik mulai untuk AI/developer berikutnya. Backend ada di
[`backend/README.md`](./backend/README.md); bagian ini mencatat status integrasi
Flutter, cara menjalankan aplikasi, validasi terakhir, dan pekerjaan lanjutan.

## Status saat ini

- UI kasir Flutter telah memakai login backend dan menampilkan produk aktif dari
  API. Informasi karyawan ditampilkan dari sesi login.
- Checkout mengirim item, metode, jumlah pembayaran, dan ID idempotensi ke API.
  Backend menghitung ulang harga, memeriksa stok, lalu menyimpan transaksi dan
  mutasi stok secara atomik.
- Access/refresh token disimpan memakai `flutter_secure_storage`; access token
  yang kedaluwarsa akan dicoba diperbarui melalui endpoint refresh.
- **Integrasi kode sudah dibuat, tetapi belum ada verifikasi end-to-end ke
  PostgreSQL.** Backend tidak berjalan di `localhost:3000` saat validasi
  terakhir.
- Tes Flutter memakai mock API; tes tersebut tidak membuktikan koneksi ke
  database nyata.

## Arsitektur dan berkas terkait

Flutter berkomunikasi dengan NestJS REST API—jangan menghubungkan Flutter
langsung ke PostgreSQL.

| Berkas | Peran |
| --- | --- |
| `lib/main.dart` | Login, UI kasir, katalog, keranjang, dan alur pembayaran |
| `lib/pos/pos_api.dart` | HTTP API, parsing produk, sesi/token, refresh, checkout |
| `backend/src/auth/` | Login dan refresh JWT |
| `backend/src/products/` | Daftar produk aktif |
| `backend/src/transactions/` | Checkout, validasi stok, transaksi dan log stok |
| `test/pos_api_test.dart` | Kontrak HTTP menggunakan mock server |
| `test/pos_widget_test.dart` | UI, login, dan checkout menggunakan fake API |

Metode pembayaran di UI dipetakan ke nilai API: Tunai → `cash`, QRIS →
`e_wallet`, Kartu → `card`. Setelah checkout berhasil, Flutter memuat ulang
katalog agar stok terbaru terlihat. Antrean offline/SQLite **belum
diimplementasikan**.

## Menjalankan backend dan aplikasi

Ikuti prasyarat serta instruksi lengkap di [`backend/README.md`](./backend/README.md).
Ringkasan setup lokal:

1. Dari root repository, masuk ke folder backend dan jalankan PostgreSQL:

   ```powershell
   Set-Location backend
   docker compose up -d postgres
   ```

2. Buat `.env` lokal jika belum ada:

   ```powershell
   if (-not (Test-Path .env)) { Copy-Item .env.example .env }
   ```

   Isi `DATABASE_URL`, secret JWT access dan refresh yang berbeda (masing-masing
   minimal 32 karakter), username seed admin, dan password seed admin minimal
   12 karakter. File `.env` dibaca dari folder kerja `backend`. **Jangan
   masukkan nilai `.env` atau credential ke README, log, commit, atau chat.**
3. Tetap dari folder `backend`, jalankan:

   ```powershell
   npm install
   npm run prisma:generate
   npm run prisma:migrate
   npm run prisma:seed
   npm run start:dev
   ```

   Biarkan server berjalan di terminal ini. Buka terminal kedua dari root
   repository untuk langkah Flutter berikutnya.

4. Di terminal kedua, pasang dependency Flutter bila diperlukan. Jika Flutter
   di Windows mengeluhkan symlink untuk plugin, aktifkan Windows Developer Mode
   lalu ulangi `flutter pub get`.

   ```powershell
   flutter pub get
   ```

5. Pastikan API dan database siap. Endpoint `/health` menjalankan query ke
   database dan mengembalikan gagal jika PostgreSQL tidak dapat diakses:

   ```powershell
   curl.exe --fail http://localhost:3000/health
   ```

6. Pilih target Flutter:

   ```powershell
   flutter devices
   flutter run -d windows
   ```

   Untuk Android Emulator, ganti `emulator-5554` jika ID yang muncul dari
   `flutter devices` berbeda:

   ```powershell
   flutter run -d emulator-5554
   ```

Default API dipilih berdasarkan platform: `http://localhost:3000` untuk Windows
dan `http://10.0.2.2:3000` untuk Android Emulator. Nilai
`--dart-define=API_BASE_URL=...` menggantikan default tersebut. Untuk ponsel
fisik, backend sudah bind ke `0.0.0.0`; pastikan ponsel dan komputer ada di
jaringan yang sama, firewall mengizinkan port 3000, lalu ganti alamat contoh
berikut dengan IP LAN komputer:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.25:3000
```

Jika lebih dari satu device terhubung, tambahkan `-d <device-id-dari-flutter-devices>`
ke perintah `flutter run`.

Untuk login lokal, gunakan username/password yang disetel untuk seed admin di
`backend/.env` (`SEED_ADMIN_USERNAME` default-nya `admin`; password berasal dari
`SEED_ADMIN_PASSWORD`). Jangan menyalin nilainya ke dokumentasi. Registrasi kasir
dinonaktifkan kecuali `REGISTER_ENABLED=true`. Gunakan HTTPS untuk server
produksi; konfigurasi HTTP cleartext hanya diaktifkan untuk Android debug.

## Validasi dan batasan yang diketahui

Validasi terakhir:

- `flutter test` — lulus (6 tes; API mock dan widget).
- `flutter analyze` — tidak menemukan masalah.
- `git diff --check` — lulus.
- Pemeriksaan `http://localhost:3000/health` — gagal karena backend tidak sedang
  berjalan, jadi PostgreSQL belum teruji dari aplikasi.
- `flutter build apk --debug` — tidak dapat dijalankan karena Android SDK tidak
  tersedia di lingkungan sebelumnya.

Tab Produk mendukung penambahan, pengubahan, dan penonaktifan produk. Tab Stok
menampilkan jumlah stok, stok minimum, serta penyesuaian stok untuk admin.
Tab Transaksi menampilkan ringkasan penjualan hari ini dan riwayat transaksi.
Pencarian dapat mencocokkan barcode yang diketik, tetapi integrasi perangkat
barcode scanner belum dibuat. Belum ada sinkronisasi offline.

## Prioritas lanjutan

1. Jalankan backend dan PostgreSQL, lalu uji login, daftar produk, checkout,
   perubahan stok, serta transaksi tersimpan secara end-to-end.
2. Build dan uji APK Android pada emulator/perangkat; verifikasi konfigurasi
   `API_BASE_URL`, izin jaringan, dan secure storage.
3. Uji operasi Produk, Stok, dan Transaksi melalui backend/PostgreSQL nyata.
4. Setelah alur online stabil, sepakati kebutuhan offline sebelum menambahkan
   penyimpanan lokal dan sinkronisasi. Jangan menganggap flow tersebut sudah ada.

## Instruksi untuk AI berikutnya

- Mulai dengan membaca `git status --short`, README ini, dan bagian kode yang
  akan disentuh. Worktree berisi perubahan yang belum di-commit dari pekerjaan
  sebelumnya; pertahankan perubahan tersebut dan jangan menjalankan `git
  reset`, `git checkout`, `git clean`, atau menghapus file yang belum dipahami.
- Jangan menampilkan, menyalin, atau memasukkan secret dari `.env` ke output,
  dokumentasi, tes, atau commit.
- Pertahankan kontrak respons API `{ success, data, meta }`, otorisasi Bearer,
  refresh token, validasi stok server, dan `client_transaction_id` untuk
  mencegah checkout terduplikasi saat dicoba ulang.
- Sebelum mengubah alur checkout, jalankan tes API dan widget terkait:

  ```powershell
  flutter test test/pos_api_test.dart test/pos_widget_test.dart
  ```

  Setelah perubahan, jalankan `flutter test` dan `flutter analyze`.
- Jangan menyatakan integrasi database terverifikasi sampai backend dan
  PostgreSQL benar-benar berjalan dan uji end-to-end berhasil.
