# JTE Mart POS API

Backend REST untuk kasir JTE Mart. Service ini menggunakan NestJS, TypeScript, PostgreSQL, dan Prisma. Endpoint selain `/health` dan endpoint autentikasi memerlukan JWT access token.

## Persiapan lokal

1. Pasang Node.js 20.19+ dan Docker.
2. Dari folder `backend`, jalankan database:

   ```powershell
   docker compose up -d postgres
   ```

3. Salin `.env.example` menjadi `.env`, lalu atur `DATABASE_URL`, kedua secret JWT (masing-masing minimal 32 karakter), dan password admin seed minimal 12 karakter.
4. Instal paket, buat tabel, dan isi data awal:

   ```powershell
   npm install
   npm run prisma:generate
   npm run prisma:migrate
   npm run prisma:seed
   ```

5. Jalankan development server:

   ```powershell
   npm run start:dev
   ```

API tersedia di `http://localhost:3000`; dokumentasi Swagger di `/api/docs`.

Untuk production, bangun dengan `npm run build`, jalankan migrasi `npm run prisma:migrate`, lalu mulai dengan `npm start`. Simpan `.env` di luar source control dan gunakan secret acak terpisah. Atur `CORS_ORIGINS` sebagai daftar origin dipisah koma; gunakan daftar kosong untuk menonaktifkan CORS.

Migrasi database juga menegakkan constraint dasar pada nilai POS: stok dan harga tidak boleh negatif, kuantitas item harus positif, metode pembayaran dan jenis mutasi dibatasi oleh nilai yang digunakan backend, serta log stok harus konsisten dengan perubahan stok sebelumnya dan berikutnya.

CI backend menjalankan PostgreSQL 16, menerapkan seluruh migrasi, menjalankan seed, build, dan unit test replay sinkronisasi. Jalankan pengujian lokal dengan `npm test`; pengujian terhadap PostgreSQL riil memerlukan instance yang dapat diakses serta `DATABASE_URL` yang aman.

## Endpoint utama

| Method | Path | Fungsi |
| --- | --- | --- |
| GET | `/health` | Pemeriksaan API dan database |
| POST | `/auth/register` | Daftar kasir; dinonaktifkan kecuali `REGISTER_ENABLED=true` |
| POST | `/auth/login` | Login (dibatasi 5 percobaan/menit) |
| POST | `/auth/refresh` | Rotasi refresh token |
| POST | `/auth/logout` | Cabut refresh token aktif |
| GET/PATCH | `/users/me`, `/users/me/password` | Profil dan ganti password |
| GET/POST | `/products` | Cari/list dan buat produk |
| GET | `/products/barcode/:barcode` | Pencarian scanner |
| GET/PATCH/DELETE | `/products/:id` | Detail, ubah, dan soft-delete produk |
| GET | `/stock`, `/stock/low`, `/stock/logs` | Stok dan riwayat mutasi |
| POST | `/stock/adjustments` | Mutasi stok `in`, `out`, atau `adjustment` |
| POST/GET | `/transactions` | Checkout dan daftar transaksi |
| GET | `/transactions/:id` | Detail transaksi atau cari dengan nomor transaksi |
| GET | `/transactions/summary/today` | Ringkasan hari ini |
| POST/GET | `/sync/push`, `/sync/pull?since=<ISO8601>` | Sinkronisasi offline-first |
| GET | `/export?from=<ISO8601>&to=<ISO8601>&format=json\|csv` | Export data (ADMIN) |

Semua respons API berbentuk `{ "success": true, "message": "...", "data": ..., "meta": ... }`. Error menggunakan `{ "success": false, "message": "...", "errors": [...] }`. Daftar menggunakan `meta` untuk pagination. Harga disimpan sebagai snapshot pada item transaksi. Harga checkout online dihitung dari harga produk di server; push transaksi offline mempertahankan `unit_price` yang tersimpan di SQLite.

Perubahan stok tidak dapat dikirim melalui update produk. Gunakan adjustment stok atau transaksi; keduanya menulis `stock_logs` dalam transaksi database atomik. Push stok menerima log `in/out/adjustment` dengan `quantity_change` signed, dan log yang sama aman diulang menggunakan `id`. Log penjualan dibuat dari transaksi offline/online oleh server.

## Contoh checkout

`POST /transactions` dengan header `Authorization: Bearer <access_token>`:

```json
{
  "items": [
    { "barcode": "8991002100011", "quantity": 2 }
  ],
  "payment_amount": 10000,
  "payment_method": "cash",
  "note": "Pembelian toko"
}
```

Server membaca harga produk, menghitung total dan kembalian, memeriksa stok, membuat snapshot item, dan mencatat mutasi stok secara atomik.

## Sinkronisasi Flutter

Flutter menyimpan transaksi offline di SQLite, dengan UUID tetap untuk `client_transaction_id`; simpan juga `device_id`, waktu lokal, barcode/ID, kuantitas, harga snapshot, dan metode pembayaran. Saat koneksi kembali:

1. Kirim antrean lokal ke `POST /sync/push`. Produk menggunakan ID stabil dan `updated_at`; server menerapkan last-write-wins berdasarkan waktu, dengan server menang jika timestamp sama/lebih lama. Perubahan stok produk lewat entity `products` diabaikan—kirim perubahan inventori sebagai `stock_logs`.
2. Transaksi wajib menyertakan `client_transaction_id` unik. Push aman diulang; transaksi yang sukses membuat log `sale` server-side. Push dapat berhasil sebagian; proses setiap entri `rejected` sebelum menghapus antrean lokal.
3. Simpan `server_time` dari push/pull sebagai checkpoint sinkronisasi; panggil `GET /sync/pull?since=<checkpoint ISO-8601>` dan upsert semua entity berdasarkan ID. Sinkronisasi pull mengembalikan produk, transaksi, item transaksi, serta log stok; record soft-delete disertakan dengan `deleted_at`.

Contoh push:

```json
{
  "device_id": "desktop-kasir-01",
  "products": [],
  "transactions": [
    {
      "client_transaction_id": "5c71bb10-8f70-4d8e-95c9-bc32465d41de",
      "created_at": "2026-12-03T03:30:00.000Z",
      "payment_amount": 8000,
      "payment_method": "cash",
      "items": [
        {
          "barcode": "8991002100011",
          "quantity": 2,
          "unit_price": 4000,
          "product_name": "Air Mineral 600ml"
        }
      ]
    }
  ],
  "stock_logs": []
}
```

Contoh pull:

```http
GET /sync/pull?since=2026-12-03T03%3A00%3A00.000Z
Authorization: Bearer <access_token>
```

Setiap response sinkronisasi memuat `server_time`. Simpan checkpoint hanya setelah seluruh batch pull berhasil dipersist ke SQLite.
