# Progres Evaluasi Database POS JTE Mart

## Tujuan

- Mengevaluasi konsistensi skema Prisma, migrasi SQL awal, seed, dan alur backend NestJS.
- Memeriksa integritas data pengguna, produk, transaksi, item transaksi, stok, serta sinkronisasi offline.
- Memperbaiki hanya masalah yang terbukti relevan dan membuat migrasi baru jika diperlukan.
- Menjaga aplikasi Flutter tidak berubah.

## Kondisi awal

- Repositori berada di `C:\Users\aNip\Documents\kasir`.
- `git status --short --branch`: `## main...origin/main`; tidak ada perubahan yang terlihat.
- Belum ada file `backend/DATABASE_PROGRESS.md` sebelumnya.
- Stack backend: NestJS, PostgreSQL, Prisma.

## Tahap 1 - Pembacaan awal

### File diperiksa

- `README.md`
- `backend/README.md`
- `backend/prisma/schema.prisma`
- `backend/prisma/migrations/20261203000000_initial/migration.sql`
- `backend/prisma/seed.ts`
- `backend/package.json`
- `backend/src/transactions/transactions.service.ts`
- `backend/src/sync/sync.service.ts`
- `backend/src/stock/stock.service.ts`

### Keputusan sementara

- Migrasi lama tidak akan diedit.
- Perubahan skema hanya akan dilakukan jika ada kebutuhan yang terbukti dari kode/dokumentasi atau risiko integritas yang dapat diperbaiki dengan aman.
- Pengecekan akan dilanjutkan pada DTO, layanan produk/pengguna, dan perintah Prisma/build.

## Validasi

- Belum dijalankan; tahap ini baru membaca proyek.

## Langkah berikutnya

1. Periksa DTO dan layanan terkait untuk batasan input serta perilaku sinkronisasi.
2. Bandingkan model/database dengan penggunaan aktual Prisma.
3. Jalankan validasi skema, generate, build, dan pemeriksaan database lokal bila tersedia.

## Tahap 2 - Pemeriksaan kode dan aturan data

### File diperiksa

- `backend/src/transactions/transactions.dto.ts`
- `backend/src/stock/stock.dto.ts`
- `backend/src/sync/sync.dto.ts`
- `backend/src/products/products.service.ts`
- `backend/src/products/products.dto.ts`
- `backend/src/auth/auth.service.ts`
- `backend/.env.example`
- `backend/docker-compose.yml`

### Temuan sementara

- Skema sudah memiliki FK, cascade item terhadap transaksi, `RESTRICT` untuk produk/pengguna yang dipakai, soft-delete, dan unique idempotensi untuk transaksi serta log stok.
- DTO sudah membatasi jumlah barang/stok/harga serta nilai metode pembayaran dan tipe mutasi, tetapi aturan tersebut hanya berada di lapisan aplikasi.
- Database belum memiliki `CHECK` untuk stok negatif, kuantitas bernilai positif, atau nilainya pada log/produk.
- Tipe `payment_method` dan `change_type` masih `TEXT`; aplikasi mendefinisikan nilai yang dibatasi, tetapi database tidak menegakkannya.
- Sinkronisasi produk, transaksi, dan stok sudah menerapkan unique/idempotensi dan transaksi serializable pada perubahan stok.

### Keputusan

- Validasi Prisma/build dijalankan sebelum perubahan.
- Constraint database akan dipertimbangkan hanya untuk aturan yang sudah terbukti dari DTO dan alur layanan.

## Tahap 3 - Validasi awal

### Perintah dan hasil

- `npm ci`: berhasil; 372 paket terpasang.
- `npm run prisma:generate`: berhasil; Prisma Client v5.22.0 dibuat.
- `npx prisma validate`: berhasil; skema Prisma valid.
- `npm run build`: berhasil; backend berhasil dikompilasi.
- `git status --short --branch`: hanya `backend/DATABASE_PROGRESS.md` yang belum dilacak pada pemeriksaan awal; belum ada perubahan file aplikasi.
- Docker tidak tersedia di PATH pada lingkungan ini, sehingga database PostgreSQL lokal belum dapat dijalankan.

### Temuan yang terbukti

- Prisma schema dan migrasi awal konsisten secara struktur.
- DTO/layanan membatasi metode pembayaran, jenis mutasi, kuantitas, harga, stok minimum, dan stok awal.
- Constraint database hanya ada pada foreign key dan unique; aturan bisnis numerik serta nilai enum masih bergantung pada aplikasi.
- Risiko relevan: data negatif atau tipe mutasi/metode pembayaran invalid dapat masuk melalui akses database lain atau proses sinkronisasi yang melewati DTO.
- Migrasi baru akan menegakkan aturan yang sudah ada di aplikasi. Migrasi lama tidak akan diubah.

### Langkah berikutnya

- Tambahkan migrasi baru untuk check constraints numerik dan nilai yang sudah dibatasi aplikasi.
- Perbarui README singkatnya jika perilaku database setup/perubahan perlu dijelaskan.
- Jalankan generate, validasi, build, dan pemeriksaan status lagi.

## Tahap 4 - Migrasi constraint dan koreksi penyesuaian stok

### File diubah

- `backend/prisma/migrations/20261205161500_database_constraints/migration.sql`: migrasi baru menambahkan constraint database.
- `backend/README.md`: mencatat bahwa migrasi menegakkan constraint POS dasar.
- `backend/src/stock/stock.service.ts`: menolak penyesuaian `adjustment` yang tidak mengubah stok.
- `backend/DATABASE_PROGRESS.md`: diperbarui pada setiap tahap.

### Keputusan migrasi

- Migrasi lama tetap tidak diubah.
- Constraint numerik dan nilai yang sudah dibatasi DTO diterapkan di PostgreSQL.
- Log stok wajib memiliki `quantity_change` bukan nol, sehingga koreksi penyesuaian yang tidak mengubah stok ditolak di lapisan aplikasi.
- Konsistensi `new_stock = previous_stock + quantity_change` ditegakkan untuk mencegah log stok yang tidak merekonstruksi stok.
- Konsistensi `change_amount = payment_amount - total` ditegakkan pada transaksi.

### Risiko yang belum dapat divalidasi

- Tidak ada PostgreSQL/Docker di PATH dan tidak ada `.env`, jadi migrasi belum dijalankan terhadap instance database.
- Sintaks migrasi belum dapat diuji dengan database riil pada sesi ini.

## Tahap 5 - Validasi akhir

### Perintah dan hasil

- `npm run prisma:generate`: berhasil setelah perubahan.
- `npx prisma validate`: berhasil; pesan "The schema at prisma\schema.prisma is valid".
- `npm run build`: berhasil tanpa error.
- `git status --short --branch`: perubahan backend terpisah; tidak ada file Flutter yang berubah.
- `git diff --stat`: hanya `backend/README.md` dan `backend/src/stock/stock.service.ts` terdeteksi sebagai perubahan ter-track; migrasi dan progress merupakan file baru.

### Kondisi akhir

- Skema dan migrasi awal konsisten dan tidak diedit.
- Migrasi baru tersedia untuk menegakkan constraint numerik dan nilai bisnis yang sudah digunakan backend.
- Penyesuaian stok tanpa perubahan ditolak, mencegah log stok bernilai nol yang tidak memenuhi constraint baru.
- Tidak ada perubahan Flutter.

## Langkah berikutnya yang spesifik

1. Sediakan `.env` lokal dari `.env.example` dengan secret dan `DATABASE_URL` PostgreSQL yang valid.
2. Jalankan `docker compose up -d postgres` jika Docker tersedia.
3. Dari folder `backend`, jalankan `npm run prisma:migrate` untuk menerapkan migrasi baru.
4. Jalankan `npm run prisma:seed` jika database ingin diisi contoh awal; seed memerlukan `SEED_ADMIN_PASSWORD` minimal 12 karakter.
5. Jalankan pengujian end-to-end transaksi, penyesuaian stok, dan sinkronisasi pada database yang sudah bermigrasi untuk memverifikasi constraint terhadap data nyata.

## Tahap 6 - CI dan pengujian replay

### Perubahan lanjutan

- Constraint `payment_amount >= total` ditambahkan pada migrasi database constraints.
- DTO dan layanan produk diperketat untuk nilai numerik hingga, barcode/nama kosong, serta nilai produk non-negatif.
- Layanan transaksi memvalidasi kuantitas, harga item, dan pembayaran sebagai nilai Prisma yang valid.
- Workflow GitHub Actions menjalankan migrasi, seed, build, dan test dengan PostgreSQL 16.
- Unit test ditambahkan untuk replay `client_transaction_id` dan replay stock log, serta konflik mutasi stok.

### Validasi yang berhasil

- `npm run prisma:generate`: berhasil.
- `npx prisma validate` dengan placeholder `DATABASE_URL`: berhasil.
- `npm run build`: berhasil.
- `npm test`: 2 suite dan 4 test berhasil.

### Batas validasi

- Tidak ada Docker atau PostgreSQL client/instance nyata pada mesin ini, jadi migrasi belum dieksekusi terhadap database PostgreSQL riil.
- CI menyediakan jalur eksekusi migrasi nyata pada PostgreSQL 16, tetapi hasil eksekusi masih memerlukan jalannya workflow di GitHub.
