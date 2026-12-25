# Bloomify

**Aplikasi Manajemen Toko Bunga Berbasis Flutter**

[![Flutter](https://img.shields.io/badge/Flutter-3.41.9-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-%5E3.11.5-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![SQLite](https://img.shields.io/badge/Database-SQLite-003B57?logo=sqlite&logoColor=white)](https://pub.dev/packages/sqflite)
[![Riverpod](https://img.shields.io/badge/State-Riverpod-3F51B5)](https://pub.dev/packages/flutter_riverpod)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Bloomify adalah aplikasi mobile untuk mendukung operasional harian toko bunga, mulai dari pengelolaan inventori bunga, katalog rangkaian, pesanan dan pengiriman, laporan penjualan, hingga pengingat tanggal penting pelanggan. Seluruh data disimpan secara lokal di perangkat menggunakan SQLite tanpa memerlukan server backend.

**Repository:** [github.com/JUNKZARD/BLOOMIFY](https://github.com/JUNKZARD/BLOOMIFY)

## Daftar Isi

1. [Identitas Pengembang](#identitas-pengembang)
2. [Tentang Aplikasi](#tentang-aplikasi)
3. [Fitur Utama](#fitur-utama)
4. [Aturan Bisnis](#aturan-bisnis)
5. [Teknologi](#teknologi)
6. [Arsitektur dan Struktur Proyek](#arsitektur-dan-struktur-proyek)
7. [Database](#database)
8. [Instalasi dan Menjalankan Aplikasi](#instalasi-dan-menjalankan-aplikasi)
9. [Pengujian](#pengujian)
10. [Screenshot Aplikasi](#screenshot-aplikasi)
11. [Keterbatasan](#keterbatasan)
12. [Build APK Release](#build-apk-release)
13. [Repository dan Lisensi](#repository-dan-lisensi)

## Identitas Pengembang

| Keterangan | Informasi |
|---|---|
| Nama Lengkap | Anak Agung Gde Agung Pandu Aria Putra |
| NIM | 2401020090 |
| Program Studi | Informatika |
| Mata Kuliah | Pemrograman Mobile |

## Tentang Aplikasi

### Latar Belakang

Operasional toko bunga melibatkan banyak data yang saling terkait: stok tangkai bunga, komposisi rangkaian, pesanan pelanggan, jadwal pengiriman, dan laporan penjualan. Pencatatan manual berisiko menimbulkan selisih stok dan kesalahan perhitungan harga. Bloomify menyatukan proses tersebut dalam satu aplikasi berbasis Flutter dengan basis data lokal.

### Tujuan

- Menyediakan pencatatan inventori bunga dan pergerakan stok yang terukur.
- Memudahkan pengelolaan katalog rangkaian beserta komposisi bunganya.
- Menangani alur pesanan dari pembuatan hingga selesai atau dibatalkan.
- Menjaga konsistensi stok saat pesanan diproses maupun dibatalkan.
- Menyajikan ringkasan dashboard dan laporan penjualan berdasarkan transaksi nyata.
- Membantu mengingat tanggal penting pelanggan.

### Permasalahan yang Diselesaikan

- Data stok bunga tersebar dan sulit dipantau ketika stok menipis.
- Harga katalog dan buket custom rawan salah hitung.
- Stok tidak konsisten saat pesanan diproses atau dibatalkan.
- Validasi jadwal pengiriman dan ongkos kirim masih dilakukan manual.
- Laporan penjualan membutuhkan data akurat yang hanya menghitung transaksi selesai.
- Tanggal penting pelanggan seperti ulang tahun dan anniversary mudah terlewat.

### Target Pengguna

Pemilik toko bunga, staf administrasi, dan florist yang mengelola operasional toko bunga melalui perangkat mobile.

## Fitur Utama

### A. Manajemen Inventori (Inventory Management)

- Tambah, lihat, ubah, cari, dan arsipkan jenis bunga.
- Pencatatan harga per tangkai, stok tangkai, satuan (default `tangkai`), dan batas stok minimum.
- Penyesuaian stok masuk dan keluar dengan alasan yang wajib diisi.
- Riwayat pergerakan stok tersimpan di tabel `stock_movements`.
- Validasi stok: perubahan tidak boleh nol, stok tidak boleh negatif, dan nama bunga tidak boleh duplikat.
- Indikator stok menipis berdasarkan `low_stock_threshold`.
- Pengarsipan bunga menggunakan soft delete (`is_active`) tanpa menghapus riwayat transaksi.

### B. Manajemen Katalog Rangkaian (Catalog Management)

- Katalog tiga jenis rangkaian: buket (`bouquet`), bunga meja (`table_flower`), dan papan ucapan (`congratulatory_board`).
- Tambah, lihat, ubah, cari, filter kategori, dan arsipkan produk katalog.
- Pengelolaan komposisi bunga per rangkaian (`arrangement_flowers`) beserta jumlah tangkai per unit.
- Validasi komposisi: minimal satu bunga, jumlah tangkai lebih dari nol, tidak boleh duplikat, dan bunga arsip tidak dapat dipilih.
- Perubahan katalog tidak mengubah snapshot data pada pesanan yang sudah dibuat.

### C. Manajemen Pesanan (Order Management)

- Pemesanan produk katalog dan buket custom dengan pilihan jenis bunga serta jumlah tangkai.
- Input nama dan nomor telepon pelanggan, alamat pengiriman, jarak pengiriman, jadwal pengiriman, dan kartu ucapan.
- Perhitungan otomatis harga item, harga buket custom, subtotal, ongkos kirim, dan total pesanan.
- Validasi lead time pengiriman dan batas 150 karakter kartu ucapan.
- Daftar pesanan dengan pencarian pelanggan dan filter status.
- Detail pesanan menampilkan item, kebutuhan bunga, kartu ucapan, subtotal, ongkos kirim, dan total.
- Alur status pesanan: `pending` → `processing` → `ready` → `completed`, serta `rejected` atau `cancelled`.
- Alur status pengiriman: `waiting` → `on_delivery` → `delivered`.
- Pemrosesan pesanan mengurangi stok secara atomik dan menolak pesanan bila stok tidak mencukupi.
- Pembatalan pesanan mengembalikan stok tepat satu kali untuk pesanan yang stoknya sudah dipotong.

### D. Dashboard

- Ringkasan total penjualan hari ini dan jumlah transaksi selesai hari ini.
- Ringkasan jumlah pesanan `pending`, `processing`, dan dalam pengiriman.
- Ringkasan inventori: total stok tangkai, jumlah jenis bunga aktif, jumlah stok menipis, dan daftar bunga yang perlu restok.
- Daftar pesanan terbaru (maksimal 5 pesanan).
- Ringkasan pengingat tanggal penting: jumlah event hari ini dan maksimal 3 pengingat terdekat.
- Navigasi cepat ke Inventori, Katalog, Pesanan, Laporan Penjualan, dan Important Dates.

### E. Laporan Penjualan (Sales Reports)

- Filter periode: Hari Ini, 7 Hari Terakhir, 30 Hari Terakhir, Bulan Ini, dan Rentang Kustom.
- Ringkasan total pendapatan, jumlah transaksi selesai, dan rata-rata nilai transaksi.
- Grafik batang penjualan harian menggunakan `fl_chart`.
- Daftar produk terlaris berdasarkan jumlah terjual dan pendapatan produk tertinggi.
- Hanya menghitung pesanan berstatus `completed` berdasarkan tanggal transaksi `orders.created_at`.

### F. Pengingat Tanggal Penting (Important Date Reminders)

- Kategori pengingat: Birthday, Anniversary, dan Custom (`birthday`, `anniversary`, `custom`).
- Tambah, edit, cari berdasarkan nama pelanggan, filter kategori, dan arsipkan pengingat.
- Pengingat berulang setiap tahun (*recurring yearly*): aktif otomatis untuk Birthday dan Anniversary, dapat diatur untuk Custom.
- Ringkasan jumlah event hari ini dan event dalam 7 hari mendatang.
- Integrasi dashboard berupa jumlah event hari ini dan maksimal 3 pengingat terdekat.
- Pengingat terhubung ke pelanggan di tabel `customers`. Pelanggan baru dapat ditambahkan langsung dari form pengingat.
- Perhitungan tanggal tahunan menangani tanggal 29 Februari pada tahun non-kabisat sebagai 28 Februari.

## Aturan Bisnis

| Aturan | Implementasi |
|---|---|
| Harga buket custom = total harga seluruh tangkai + biaya wrapping Rp25.000 | `BusinessRules.calculateCustomBouquetPrice` |
| Buket dan bunga meja dipesan minimal 4 jam sebelum pengiriman | `ArrangementType.minimumLeadTimeHours`, `BusinessRules.validateDeliverySchedule` |
| Papan ucapan dipesan minimal 24 jam sebelum pengiriman | `ArrangementType.minimumLeadTimeHours`, `BusinessRules.validateDeliverySchedule` |
| Ongkos kirim Rp15.000 untuk jarak sampai dengan 10 km | `BusinessRules.calculateShippingFee` |
| Tambahan ongkos kirim Rp5.000 per kilometer berikutnya; kilometer tambahan dibulatkan ke atas | `BusinessRules.calculateShippingFee` |
| Kartu ucapan maksimal 150 karakter menggunakan penghitungan grapheme (`characters`) | `BusinessRules.validateGreeting` |
| Stok dikurangi saat pesanan diproses (`pending` → `processing`) secara atomik dan hanya sekali | `OrderService.processOrder` |
| Pesanan ditolak (`rejected`) jika stok tidak mencukupi, tanpa mengubah stok | `OrderService.processOrder` |
| Pembatalan setelah stok dipotong mengembalikan stok tepat satu kali | `OrderService.cancelOrder` |
| Laporan hanya menghitung pesanan `completed`; pendapatan memakai `orders.total` sekali per pesanan dan pendapatan produk memakai `order_items.line_total` | `ReportService` |
| Transisi status pesanan dan pengiriman dibatasi sesuai status yang valid | `OrderStatus.canTransitionTo`, `DeliveryStatus.canTransitionTo` |
| Pengingat tahunan menghitung occurrence berikutnya; event non-recurring yang sudah lewat tidak ditampilkan | `ReminderLogic` |

### Transisi Status

- **Pesanan:** `pending` → `processing` / `rejected` / `cancelled`; `processing` → `ready` / `cancelled`; `ready` → `completed` / `cancelled`.
- **Pengiriman:** `waiting` → `on_delivery` → `delivered`. Saat pengiriman selesai, status pesanan berubah menjadi `completed` dalam transaksi yang sama.

## Teknologi

| Komponen | Versi | Kegunaan |
|---|---|---|
| Flutter | 3.41.9 stable (lingkungan verifikasi) | Framework UI aplikasi mobile |
| Dart | SDK `^3.11.5` | Bahasa pemrograman |
| `flutter_riverpod` | `^3.3.2` | State management dan dependency injection |
| `go_router` | `^17.5.0` | Routing dan navigasi |
| `sqflite` | `^2.4.2+1` | Basis data SQLite lokal |
| `path` | `^1.9.1` | Pengelolaan path database |
| `characters` | `^1.4.1` | Penghitungan karakter grapheme |
| `fl_chart` | `^1.3.2` | Grafik batang laporan penjualan |
| `cupertino_icons` | `^1.0.8` | Ikon pendukung UI |
| `flutter_test` | SDK Flutter (dev) | Pengujian aplikasi |
| `flutter_lints` | `^6.0.0` (dev) | Aturan lint dan kualitas kode |
| `sqflite_common_ffi` | `^2.4.0+3` (dev) | Pengujian SQLite di lingkungan test |

Versi aplikasi pada `pubspec.yaml`: `1.0.0+1`.

## Arsitektur dan Struktur Proyek

Bloomify menerapkan arsitektur berlapis sederhana yang memisahkan tampilan, state management, logika bisnis, dan akses database.

```mermaid
flowchart LR
    UI["UI Layer<br/>Screens & Widgets"] --> P["Provider Layer<br/>Riverpod"]
    P --> S["Service Layer<br/>Aturan Bisnis & Query"]
    S --> DB[("SQLite Lokal<br/>bloomify.db")]
```

| Lapisan | Lokasi | Tanggung Jawab |
|---|---|---|
| UI | `lib/ui/` | Screen, widget reusable, tema, dan format tampilan |
| Provider | `lib/providers/` | `FutureProvider` dan `FutureProvider.family` Riverpod |
| Service | `lib/services/` | Query SQLite, validasi, aturan bisnis, dan transaksi |
| Model | `lib/models/` | Representasi data dengan `fromMap`/`toMap` |
| Router | `lib/router/` | Konfigurasi navigasi `go_router` |

### Struktur Folder

```text
lib/
├── main.dart                         # ProviderScope + BloomifyApp (MaterialApp.router)
├── models/                           # Flower, Arrangement, Order, Customer, ImportantDate, dll.
├── providers/                        # Provider Riverpod untuk database, service, dan data
├── router/
│   └── app_router.dart               # Routing go_router dengan ShellRoute + NavigationBar
├── services/
│   ├── database_service.dart         # Inisialisasi SQLite, schema, dan migrasi (versi 3)
│   ├── business_rules.dart           # Aturan bisnis murni
│   ├── flower_service.dart           # CRUD bunga, stok, stock_movements
│   ├── catalog_service.dart          # CRUD rangkaian dan komposisi bunga
│   ├── order_service.dart            # Pesanan, stok, status, pengiriman, pembatalan
│   ├── report_service.dart           # Ringkasan dashboard dan laporan penjualan
│   ├── customer_service.dart         # Pengelolaan data pelanggan
│   ├── important_date_service.dart   # CRUD pengingat tanggal penting
│   └── reminder_logic.dart           # Perhitungan pengingat tahunan
└── ui/
    ├── screens/                      # 8 screen aplikasi
    ├── theme/
    │   └── bloomify_theme.dart       # Warna dan tema Material 3
    └── widgets/                      # Widget reusable (cards, dialog, state views, dll.)
test/
├── services/                         # Unit dan integration test service + SQLite
├── ui/                               # Widget test per screen
└── widget_test.dart                  # Smoke test aplikasi
docs/
└── screenshots/                      # Dokumentasi screenshot aplikasi
```

### Routing

Aplikasi menggunakan `go_router` dengan `ShellRoute` dan `NavigationBar` bawah.

| Route | Screen | Keterangan |
|---|---|---|
| `/` | `DashboardScreen` | Tab Beranda |
| `/inventory` | `InventoryScreen` | Tab Inventori |
| `/catalog` | `CatalogScreen` | Tab Katalog |
| `/orders` | `OrdersScreen` | Tab Pesanan |
| `/reports` | `ReportsScreen` | Tab Laporan |
| `/important-dates` | `ImportantDatesScreen` | Tab Pengingat |
| `/orders/new` | `CreateOrderScreen` | Form buat pesanan (di luar shell) |
| `/orders/:id` | `OrderDetailScreen` | Detail dan aksi pesanan (di luar shell) |

## Database

Bloomify menggunakan **SQLite lokal** melalui package `sqflite`. Database disimpan di perangkat dengan nama `bloomify.db`. Aplikasi tidak menggunakan backend server terpusat, tidak membutuhkan koneksi API, dan tidak memiliki sinkronisasi cloud.

- **Versi database:** 3 (`DatabaseService.databaseVersion`).
- **Foreign key:** `PRAGMA foreign_keys = ON` pada `onConfigure`.
- **Persistence:** data tetap tersimpan setelah aplikasi ditutup dan dibuka kembali.
- **Transaksi:** operasi multi-tabel dan perubahan stok dijalankan di dalam `_database.transaction`.
- **Soft delete:** kolom `is_active` pada `flowers`, `arrangements`, dan `important_dates`.
- **Snapshot data:** pesanan menyimpan nama/telepon/alamat pelanggan, nama/harga item, serta nama/kebutuhan bunga sehingga perubahan data master tidak memengaruhi riwayat.

### Tabel Database

| Tabel | Fungsi | Relasi Utama |
|---|---|---|
| `flowers` | Data bunga, harga per tangkai, stok, satuan, batas stok minimum, status aktif | Direferensikan oleh `arrangement_flowers`, `order_item_flowers`, `stock_movements` |
| `arrangements` | Data produk rangkaian: nama, tipe, harga, deskripsi, status aktif | Memiliki komposisi di `arrangement_flowers`; direferensikan `order_items` |
| `arrangement_flowers` | Komposisi bunga per rangkaian dan jumlah tangkai per unit | `arrangement_id` → `arrangements` (CASCADE), `flower_id` → `flowers` (RESTRICT) |
| `customers` | Data pelanggan: nama, telepon, email, alamat | Direferensikan oleh `orders` dan `important_dates` |
| `orders` | Pesanan, snapshot pelanggan, jadwal dan jarak kirim, kartu ucapan, biaya, status pesanan, status pengiriman | `customer_id` → `customers` (SET NULL); memiliki item di `order_items` |
| `order_items` | Item pesanan: snapshot nama, tipe, jumlah, harga satuan, total baris | `order_id` → `orders` (CASCADE), `arrangement_id` → `arrangements` (SET NULL) |
| `order_item_flowers` | Snapshot kebutuhan bunga per item pesanan | `order_item_id` → `order_items` (CASCADE), `flower_id` → `flowers` (RESTRICT) |
| `stock_movements` | Riwayat perubahan stok bunga, alasan, dan referensi pesanan | `flower_id` → `flowers` (RESTRICT), `order_id` → `orders` (SET NULL) |
| `important_dates` | Pengingat tanggal penting: kategori, judul, tanggal, catatan, status berulang tahunan, status aktif | `customer_id` → `customers` (CASCADE) |

Index database: `idx_orders_status`, `idx_orders_delivery_at`, `idx_order_items_order_id`, `idx_order_item_flowers_item_id`, dan `idx_important_dates_customer_id`.

### Migrasi Database

`DatabaseService.onUpgrade` menangani pembaruan schema:

- **v1 → v2:** menambahkan kolom `unit` dan `is_active` pada tabel `flowers`.
- **v2 → v3:** memastikan kolom `event_type`, `is_recurring`, `is_active`, dan `created_at` tersedia pada tabel `important_dates`.

## Instalasi dan Menjalankan Aplikasi

### Prasyarat

- Flutter SDK stable dengan Dart SDK `^3.11.5`.
- Android Studio/Android SDK atau perangkat/emulator Android.
- Git.

### Langkah Menjalankan

1. Clone repository:

   ```bash
   git clone https://github.com/JUNKZARD/BLOOMIFY.git
   ```

2. Masuk ke folder project:

   ```bash
   cd BLOOMIFY
   ```

3. Unduh dependency:

   ```bash
   flutter pub get
   ```

4. Periksa perangkat yang tersedia (opsional):

   ```bash
   flutter devices
   ```

5. Jalankan aplikasi:

   ```bash
   flutter run
   ```

Database `bloomify.db` dibuat otomatis saat aplikasi pertama kali dijalankan. Tidak diperlukan konfigurasi server, API key, atau environment variable.

## Pengujian

### Perintah Pengujian

```bash
dart format lib test
flutter analyze
flutter test
```

### Hasil Verifikasi

Diverifikasi pada 25 Desember 2026:

| Perintah | Hasil |
|---|---|
| `dart format lib test` | 68 file diformat, 0 file berubah |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 104/104 test lulus |

### Jenis Pengujian

- **Unit testing:** aturan bisnis (`business_rules_test.dart`) dan logika pengingat (`reminder_logic_test.dart`).
- **Integration testing:** service dengan SQLite in-memory menggunakan `sqflite_common_ffi`, mencakup CRUD, foreign key, rollback transaksi, persistensi setelah close/reopen database, migrasi v1→v2 dan v2→v3, alur pesanan dan stok, laporan penjualan, serta layanan pelanggan dan tanggal penting.
- **Widget testing:** layar Inventori, Katalog, Pesanan, Buat Pesanan, Detail Pesanan, Dashboard, Laporan Penjualan, Important Dates, dan smoke test aplikasi di `test/widget_test.dart`.

Pengujian E2E pada perangkat Android fisik/emulator belum dilakukan karena package `integration_test` tidak terpasang pada project ini.

## Screenshot Aplikasi

Seluruh screenshot berikut merupakan tangkapan layar asli aplikasi Bloomify yang tersimpan di folder `docs/screenshots/foto/`.

| No | Layar | File |
|---|---|---|
| 1 | Dashboard | `docs/screenshots/foto/dashboard_beranda.jpg` |
| 2 | Inventori Bunga | `docs/screenshots/foto/dashboard_inventori.jpg` |
| 3 | Katalog Rangkaian | `docs/screenshots/foto/katalog.jpg` |
| 4 | Manajemen Pesanan | `docs/screenshots/foto/dashboard_pesanan.jpg`, `docs/screenshots/foto/pesanan_ditolak.jpg` |
| 5 | Laporan Penjualan | `docs/screenshots/foto/dashboard_laporan.jpg` |
| 6 | Pengingat Tanggal Penting | `docs/screenshots/foto/dashboard_dates.jpg` |

### 1. Dashboard

Tampilan utama Dashboard dengan ringkasan penjualan hari ini, menu pengelolaan, ringkasan status pesanan dan stok, serta pengingat tanggal penting.

![Dashboard Bloomify](docs/screenshots/foto/dashboard_beranda.jpg)

### 2. Inventori Bunga

Daftar jenis bunga beserta harga per tangkai, stok, indikator stok aman, dan aksi penyesuaian stok.

![Inventori Bunga Bloomify](docs/screenshots/foto/dashboard_inventori.jpg)

### 3. Katalog Rangkaian

Daftar produk katalog berupa buket beserta harga, komposisi bunga, filter kategori, dan aksi pengelolaan.

![Katalog Rangkaian Bloomify](docs/screenshots/foto/katalog.jpg)

### 4. Manajemen Pesanan

Daftar pesanan dengan ringkasan status, pencarian, filter status, dan detail jadwal pengiriman.

![Daftar Pesanan Bloomify](docs/screenshots/foto/dashboard_pesanan.jpg)

Tampilan detail pesanan yang ditolak karena stok bunga tidak mencukupi beserta rincian kekurangan stok.

![Detail Pesanan Ditolak Bloomify](docs/screenshots/foto/pesanan_ditolak.jpg)

### 5. Laporan Penjualan

Tampilan Laporan Penjualan beserta filter periode. Screenshot ini menampilkan kondisi belum ada pesanan selesai pada periode terpilih.

![Laporan Penjualan Bloomify](docs/screenshots/foto/dashboard_laporan.jpg)

### 6. Pengingat Tanggal Penting

Daftar pengingat tanggal penting pelanggan beserta kategori event, status pengulangan tahunan, pencarian, filter kategori, dan ringkasan event mendatang.

![Pengingat Tanggal Penting Bloomify](docs/screenshots/foto/dashboard_dates.jpg)

Daftar file dan keterangan screenshot juga tersedia di [`docs/screenshots/README.md`](docs/screenshots/README.md).

## Keterbatasan

- Database bersifat lokal di perangkat dan belum memiliki sinkronisasi cloud, backup otomatis, atau dukungan multi-perangkat.
- Pengingat tanggal penting baru tersedia di dalam aplikasi (layar Important Dates dan dashboard); belum ada push notification, local notification, atau penjadwal latar belakang.
- Manajemen pelanggan masih terbatas pada penambahan pelanggan dari form pengingat; belum ada layar khusus untuk melihat, mengubah, atau menghapus daftar pelanggan.
- Form buat pesanan mengisi identitas pelanggan secara manual sebagai snapshot; belum memilih pelanggan dari tabel `customers`.
- Belum ada autentikasi, peran pengguna, atau pembatasan hak akses.
- Belum ada integrasi pembayaran online, pengiriman kurir eksternal, atau ekspor laporan PDF/Excel.
- Kolom `image_path` pada tabel `arrangements` belum memiliki UI unggah atau pengelolaan gambar produk.
- Build APK release tidak disertakan di repository karena folder `build/` diabaikan Git.

## Build APK Release

Jalankan perintah berikut untuk membuat APK release:

```bash
flutter build apk --release
```

Lokasi output APK:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Folder `build/` diabaikan oleh Git sehingga APK release tidak tersedia di repository GitHub dan perlu dibuild secara lokal.

## Repository dan Lisensi

- **Repository:** [github.com/JUNKZARD/BLOOMIFY](https://github.com/JUNKZARD/BLOOMIFY)
- **Lisensi:** [MIT License](LICENSE)

Bloomify didistribusikan di bawah **MIT License**. Anda bebas menggunakan, menyalin, memodifikasi, menggabungkan, menerbitkan, mendistribusikan, dan menjual salinan perangkat lunak ini dengan syarat mencantumkan hak cipta serta izin MIT pada salinan atau bagian substansial perangkat lunak.

Perangkat lunak disediakan "sebagaimana adanya" (*as is*) tanpa jaminan apa pun, baik tersurat maupun tersirat. Lihat file [`LICENSE`](LICENSE) untuk ketentuan lengkap.

Copyright © 2026 Anak Agung Gde Agung Pandu Aria Putra.
