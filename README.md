# Bloomify

**Aplikasi Manajemen Toko Bunga Berbasis Flutter**

Bloomify adalah aplikasi mobile untuk membantu operasional toko bunga dalam mengelola katalog rangkaian, inventori bunga, pesanan, pengiriman, laporan penjualan, dan pengingat tanggal penting pelanggan. Seluruh data disimpan secara lokal menggunakan SQLite sehingga aplikasi dapat digunakan tanpa server backend.

Repository: [https://github.com/JUNKZARD/BLOOMIFY](https://github.com/JUNKZARD/BLOOMIFY)

## Identitas Pengembang

| Keterangan | Informasi |
|---|---|
| Nama Lengkap | Anak Agung Gde Agung Pandu Aria Putra |
| NIM | 2401020090 |
| Program Studi | Informatika |
| Mata Kuliah | Pemograman mobile |

## Project Overview

### Latar Belakang

Pengelolaan toko bunga melibatkan banyak pencatatan yang saling berkaitan, mulai dari stok tangkai bunga, komposisi rangkaian, pesanan pelanggan, jadwal pengiriman, hingga laporan penjualan. Jika dilakukan secara manual, data stok dan pesanan mudah tidak sinkron. Bloomify hadir sebagai aplikasi Flutter yang menyatukan proses-proses tersebut dalam satu basis data lokal di perangkat.

### Tujuan Pengembangan

- Menyediakan pencatatan inventori bunga dan pergerakan stok yang terukur.
- Memudahkan pengelolaan katalog rangkaian bunga beserta komposisinya.
- Menangani alur pesanan dari pembuatan hingga selesai atau dibatalkan, termasuk pengurangan dan pengembalian stok.
- Menyajikan ringkasan dashboard dan laporan penjualan berdasarkan data transaksi nyata.
- Membantu mengingat tanggal penting pelanggan seperti ulang tahun dan anniversary.

### Permasalahan yang Diselesaikan

- Pencatatan stok bunga yang tersebar dan sulit dipantau ketika stok menipis.
- Perhitungan harga rangkaian katalog maupun buket custom yang rawan keliru.
- Risiko stok tidak konsisten saat pesanan diproses atau dibatalkan.
- Validasi jadwal pengiriman dan ongkir yang bergantung pada jarak dan jenis produk.
- Kebutuhan laporan penjualan yang hanya menghitung transaksi berstatus selesai (`completed`).
- Pengingat tanggal penting pelanggan yang sering terlewat.

### Target Pengguna

Pemilik toko bunga, staf administrasi, dan florist yang mengelola operasional harian toko bunga dari perangkat mobile.

## Features

### A. Inventory Management

- CRUD jenis bunga: nama, harga per tangkai, stok, satuan (default `tangkai`), dan batas stok minimum.
- Pengelolaan stok per tangkai melalui penyesuaian stok masuk atau keluar dengan alasan wajib diisi.
- Pencatatan setiap perubahan stok ke tabel `stock_movements` (alasan `initial_stock`, `order_processed`, `order_cancelled`, atau alasan bebas dari penyesuaian manual).
- Validasi stok: perubahan tidak boleh nol, stok tidak boleh negatif, dan nama bunga tidak boleh duplikat.
- Indikator stok menipis berdasarkan `low_stock_threshold`, ringkasan jumlah jenis bunga aktif, total tangkai, dan daftar stok menipis.
- Pencarian nama bunga dan pengarsipan bunga (soft delete melalui `is_active`) tanpa menghapus riwayat transaksi.

### B. Flower Catalog Management

- Katalog tiga jenis rangkaian: buket (`bouquet`), bunga meja (`table_flower`), dan papan ucapan (`congratulatory_board`).
- CRUD produk katalog beserta nama, tipe, harga, dan deskripsi.
- Pengelolaan komposisi bunga per rangkaian (`arrangement_flowers`) dengan jumlah tangkai per unit.
- Validasi komposisi: minimal satu bunga, jumlah tangkai lebih dari nol, tidak ada bunga duplikat, dan bunga yang sudah diarsipkan tidak dapat dipilih.
- Filter kategori, pencarian nama produk, dan opsi menampilkan produk terarsip.
- Perubahan katalog tidak mengubah snapshot data pada pesanan yang sudah dibuat.

### C. Order Management

- Pemesanan produk katalog dan pesanan buket custom dengan memilih jenis bunga serta jumlah tangkai per buket.
- Input data pelanggan (nama, nomor telepon), alamat pengiriman, jarak pengiriman (km), jadwal pengiriman, dan kartu ucapan.
- Perhitungan otomatis harga item katalog, harga buket custom, subtotal, ongkos kirim, dan total pesanan.
- Validasi jadwal pengiriman sesuai lead time setiap tipe rangkaian dan batas maksimal 150 karakter kartu ucapan.
- Daftar pesanan dengan pencarian nama/telepon pelanggan dan filter status.
- Detail pesanan menampilkan rincian item, kebutuhan bunga, kartu ucapan, subtotal, ongkir, dan total.
- Alur status pesanan: `pending` → `processing` → `ready` → `completed`, serta status `rejected` atau `cancelled`.
- Status pengiriman: `waiting` → `on_delivery` → `delivered`.
- Proses pesanan (`pending` → `processing`) mengurangi stok secara atomik dan menolak pesanan (`rejected`) jika stok tidak mencukupi.
- Pembatalan pesanan mengembalikan stok tepat satu kali untuk pesanan yang stoknya sudah dipotong.

### D. Dashboard

- Ringkasan total penjualan hari ini (hanya pesanan `completed`), jumlah transaksi selesai hari ini.
- Ringkasan status pesanan: menunggu proses (`pending`), diproses (`processing`), dan dalam pengiriman (`on_delivery`).
- Ringkasan inventori: total stok tangkai, jumlah jenis bunga aktif, jumlah bunga dengan stok menipis, serta daftar stok menipis.
- Daftar pesanan terbaru (maksimal 5 pesanan).
- Ringkasan pengingat tanggal penting: jumlah event hari ini dan maksimal 3 pengingat terdekat.
- Menu navigasi cepat ke Inventori, Katalog, Pesanan, Laporan Penjualan, dan Important Dates.

### E. Sales Reports

- Laporan penjualan dengan filter periode: Hari Ini, 7 Hari Terakhir, 30 Hari Terakhir, Bulan Ini, dan Rentang Kustom melalui date range picker.
- Ringkasan total pendapatan (termasuk ongkir), jumlah transaksi selesai, dan rata-rata nilai transaksi.
- Grafik batang harian menggunakan `fl_chart`.
- Produk terlaris berdasarkan jumlah terjual (maksimal 5 produk) dan pendapatan produk tertinggi (maksimal 5 produk).
- Hanya menghitung pesanan berstatus `completed` berdasarkan tanggal transaksi `orders.created_at`.

### F. Important Date Reminders

- Pencatatan pengingat tanggal penting pelanggan dengan kategori **Birthday**, **Anniversary**, dan **Custom**. Kategori event disimpan sebagai `birthday`, `anniversary`, atau `custom`.
- Tambah, edit, cari berdasarkan nama pelanggan, filter kategori, dan arsipkan pengingat (`is_active = 0`).
- Pengingat berulang setiap tahun (*recurring yearly*) dapat diatur; Birthday dan Anniversary aktif secara default, sedangkan Custom dapat diaktifkan atau dinonaktifkan.
- Ringkasan jumlah event hari ini dan event dalam 7 hari mendatang pada layar Important Dates.
- Integrasi dashboard: menampilkan jumlah event hari ini dan maksimal 3 pengingat terdekat.
- Setiap pengingat terhubung ke pelanggan di tabel `customers`. Pelanggan baru dapat ditambahkan langsung dari form pengingat (nama dan nomor telepon wajib; email dan alamat opsional).
- Perhitungan tanggal berikutnya untuk event tahunan, termasuk kebijakan tanggal 29 Februari pada tahun non-kabisat (dihitung sebagai 28 Februari).

## Business Rules

Aturan bisnis berikut diterapkan pada implementasi aktual:

| Aturan | Implementasi |
|---|---|
| Harga buket custom = total harga seluruh tangkai + biaya wrapping Rp25.000 | `BusinessRules.calculateCustomBouquetPrice` |
| Buket dan bunga meja harus dipesan minimal 4 jam sebelum waktu pengiriman | `ArrangementType.minimumLeadTimeHours`, `BusinessRules.validateDeliverySchedule` |
| Papan ucapan harus dipesan minimal 24 jam sebelum waktu pengiriman | `ArrangementType.minimumLeadTimeHours`, `BusinessRules.validateDeliverySchedule` |
| Ongkos kirim Rp15.000 untuk jarak sampai dengan 10 km | `BusinessRules.calculateShippingFee` |
| Tambahan ongkos kirim Rp5.000 per kilometer berikutnya; kilometer tambahan dibulatkan ke atas | `BusinessRules.calculateShippingFee` |
| Kartu ucapan maksimal 150 karakter (penghitungan grapheme menggunakan package `characters`) | `BusinessRules.validateGreeting` |
| Stok dikurangi saat pesanan diproses (`pending` → `processing`) secara atomik dan hanya sekali | `OrderService.processOrder` |
| Pesanan ditolak (`rejected`) jika stok salah satu bunga tidak mencukupi, tanpa mengubah stok | `OrderService.processOrder` |
| Pesanan yang dibatalkan setelah stok dipotong mengembalikan stok tepat satu kali | `OrderService.cancelOrder` |
| Laporan hanya menghitung pesanan `completed`; total pendapatan memakai `orders.total` satu kali per pesanan dan pendapatan produk memakai `order_items.line_total` | `ReportService` |
| Transisi status pesanan dan pengiriman dibatasi sesuai status yang valid | `OrderStatus.canTransitionTo`, `DeliveryStatus.canTransitionTo`, `OrderService` |
| Pengingat tahunan menghitung occurrence berikutnya; event non-recurring yang sudah lewat tidak ditampilkan di daftar mendatang | `ReminderLogic` |

Transisi status utama:

- **Pesanan:** `pending` → `processing` / `rejected` / `cancelled`; `processing` → `ready` / `cancelled`; `ready` → `completed` / `cancelled`.
- **Pengiriman:** `waiting` → `on_delivery` → `delivered`. Saat pengiriman ditandai selesai (`delivered`), status pesanan menjadi `completed` dalam transaksi yang sama.

## Teknologi yang Digunakan

Versi di bawah ini mengacu pada `pubspec.yaml` dan lingkungan pengembangan yang digunakan saat verifikasi.

| Teknologi / Package | Versi | Kegunaan |
|---|---|---|
| Flutter | 3.41.9 stable (lingkungan verifikasi) | Framework UI aplikasi mobile |
| Dart | SDK `^3.11.5` | Bahasa pemrograman |
| `flutter_riverpod` | `^3.3.2` | State management dan dependency injection |
| `go_router` | `^17.5.0` | Routing dan navigasi aplikasi |
| `sqflite` | `^2.4.2+1` | Basis data SQLite lokal |
| `path` | `^1.9.1` | Penggabungan path file database |
| `characters` | `^1.4.1` | Penghitungan karakter grapheme kartu ucapan |
| `fl_chart` | `^1.3.2` | Grafik batang pada laporan penjualan |
| `cupertino_icons` | `^1.0.8` | Ikon pendukung UI |
| `flutter_test` | SDK Flutter (dev) | Pengujian unit, integrasi, dan widget |
| `flutter_lints` | `^6.0.0` (dev) | Aturan lint dan kualitas kode |
| `sqflite_common_ffi` | `^2.4.0+3` (dev) | Pengujian SQLite di lingkungan desktop/test |

Versi aplikasi pada `pubspec.yaml`: `1.0.0+1`.

## Architecture & Project Structure

Bloomify menggunakan arsitektur berlapis yang sederhana:

1. **UI Layer** (`lib/ui/`): screen dan widget reusable membaca state melalui Riverpod.
2. **Provider Layer** (`lib/providers/`): `FutureProvider` dan `FutureProvider.family` Riverpod untuk mengakses service serta data.
3. **Service Layer** (`lib/services/`): seluruh query SQLite, validasi aturan bisnis, transaksi database, dan logika laporan berada di lapisan ini.
4. **Model Layer** (`lib/models/`): representasi data dengan `fromMap`/`toMap`.
5. **Database Layer**: SQLite lokal diakses melalui `DatabaseService` (`sqflite`) dan diinjeksikan ke service.

Struktur folder aktual:

```text
lib/
├── main.dart                         # ProviderScope + BloomifyApp (MaterialApp.router)
├── models/                           # Model data: Flower, Arrangement, Order, Customer,
│                                     # ImportantDate, SalesReport, DashboardSummary, dll.
├── providers/                        # Provider Riverpod untuk database, layanan, dan data
├── router/
│   └── app_router.dart               # Routing go_router dengan ShellRoute + NavigationBar
├── services/
│   ├── database_service.dart         # Inisialisasi SQLite, schema, migrasi (versi 3)
│   ├── business_rules.dart           # Aturan bisnis murni (harga, lead time, ongkir, ucapan)
│   ├── flower_service.dart           # CRUD bunga, stok, stock_movements
│   ├── catalog_service.dart          # CRUD rangkaian dan komposisi bunga
│   ├── order_service.dart            # Pesanan, proses stok, status, pengiriman, pembatalan
│   ├── report_service.dart           # Dashboard summary dan laporan penjualan
│   ├── customer_service.dart         # CRUD dasar pelanggan
│   ├── important_date_service.dart   # CRUD pengingat tanggal penting
│   └── reminder_logic.dart           # Logika perhitungan pengingat tahunan
└── ui/
    ├── screens/                      # 8 screen: Dashboard, Inventory, Catalog, Orders,
    │                                 # CreateOrder, OrderDetail, Reports, ImportantDates
    ├── theme/
    │   └── bloomify_theme.dart       # Warna dan tema Material 3 Bloomify
    └── widgets/                      # Widget reusable: cards, form dialog, state views,
                                      # formatters, summary stat card, responsive grid
test/
├── services/                         # Unit & integration test service + SQLite
├── ui/                               # Widget test per screen
└── widget_test.dart                  # Smoke test aplikasi
docs/
└── screenshots/                      # Dokumentasi screenshot aplikasi
```

### Routing

Aplikasi menggunakan `go_router` dengan `ShellRoute` dan `NavigationBar` bawah:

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

Bloomify menggunakan **SQLite lokal** melalui package `sqflite`. Database disimpan pada perangkat pengguna dengan nama `bloomify.db`. Aplikasi tidak menggunakan backend server terpusat, tidak membutuhkan koneksi API, dan tidak memiliki sinkronisasi cloud.

- **Versi database:** 3 (`DatabaseService.databaseVersion`).
- **Foreign key:** `PRAGMA foreign_keys = ON` dijalankan pada `onConfigure`.
- **Persistence:** data tersimpan di perangkat dan tetap ada setelah aplikasi ditutup dan dibuka kembali.
- **Transaksi:** operasi multi-tabel dan perubahan stok dijalankan di dalam `_database.transaction` agar atomik dan konsisten.
- **Soft delete:** menggunakan kolom `is_active` pada tabel `flowers`, `arrangements`, dan `important_dates`.
- **Perlindungan data historis:** pesanan menyimpan snapshot nama/telepon/alamat pelanggan, nama/harga item, dan nama/kebutuhan bunga sehingga perubahan data master tidak mengubah riwayat pesanan.

### Tabel Database

| Tabel | Fungsi | Relasi Utama |
|---|---|---|
| `flowers` | Data jenis bunga, harga per tangkai, stok, satuan, batas stok minimum, status aktif | Direferensikan oleh `arrangement_flowers`, `order_item_flowers`, `stock_movements` |
| `arrangements` | Data produk rangkaian: nama, tipe, harga, deskripsi, status aktif | Memiliki komposisi di `arrangement_flowers`; direferensikan `order_items` |
| `arrangement_flowers` | Komposisi bunga per rangkaian dan jumlah tangkai per unit | `arrangement_id` → `arrangements` (CASCADE), `flower_id` → `flowers` (RESTRICT) |
| `customers` | Data pelanggan: nama, telepon, email, alamat | Direferensikan oleh `orders` dan `important_dates` |
| `orders` | Data pesanan, snapshot pelanggan, jadwal dan jarak kirim, kartu ucapan, subtotal, ongkir, total, status pesanan, status pengiriman | `customer_id` → `customers` (SET NULL); memiliki item di `order_items` |
| `order_items` | Item pesanan: snapshot nama, tipe, jumlah, harga satuan, total baris | `order_id` → `orders` (CASCADE), `arrangement_id` → `arrangements` (SET NULL) |
| `order_item_flowers` | Snapshot kebutuhan bunga per item pesanan | `order_item_id` → `order_items` (CASCADE), `flower_id` → `flowers` (RESTRICT) |
| `stock_movements` | Riwayat perubahan stok bunga beserta alasan dan referensi pesanan | `flower_id` → `flowers` (RESTRICT), `order_id` → `orders` (SET NULL) |
| `important_dates` | Pengingat tanggal penting pelanggan: kategori event, judul, tanggal, catatan, status berulang tahunan, status aktif | `customer_id` → `customers` (CASCADE) |

Index yang tersedia: `idx_orders_status`, `idx_orders_delivery_at`, `idx_order_items_order_id`, `idx_order_item_flowers_item_id`, dan `idx_important_dates_customer_id`.

### Migrasi Database

`DatabaseService.onUpgrade` menangani pembaruan schema:

- **v1 → v2:** menambahkan kolom `unit` dan `is_active` pada tabel `flowers`.
- **v2 → v3:** memastikan kolom `event_type`, `is_recurring`, `is_active`, dan `created_at` tersedia pada tabel `important_dates`.

## Installation & Getting Started

### Prasyarat

- Flutter SDK stable dengan Dart SDK `^3.11.5`.
- Android Studio/Android SDK atau perangkat/emulator Android untuk menjalankan aplikasi mobile.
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

Database `bloomify.db` akan dibuat otomatis saat aplikasi pertama kali dijalankan. Tidak ada konfigurasi server, API key, atau environment variable yang diperlukan.

## Testing

Perintah pengujian yang digunakan:

```bash
dart format lib test
flutter analyze
flutter test
```

Hasil verifikasi pada 25 Desember 2026:

| Perintah | Hasil |
|---|---|
| `dart format lib test` | 68 file diformat, 0 file berubah |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 104/104 test lulus |

Jenis pengujian yang tersedia di folder `test/`:

- **Unit testing:** aturan bisnis (`business_rules_test.dart`) dan logika pengingat (`reminder_logic_test.dart`).
- **Integration testing:** service dengan SQLite in-memory menggunakan `sqflite_common_ffi`, mencakup CRUD, foreign key, rollback transaksi, persistensi setelah close/reopen database, migrasi database v1→v2 dan v2→v3, alur pesanan dan stok, laporan penjualan, serta layanan pelanggan dan tanggal penting.
- **Widget testing:** pengujian layar Inventori, Katalog, Pesanan, Buat Pesanan, Detail Pesanan, Dashboard, Laporan Penjualan, Important Dates, beserta smoke test aplikasi di `test/widget_test.dart`.

Belum dilakukan pengujian E2E pada perangkat Android fisik/emulator (package `integration_test` tidak terpasang pada project ini).

## Application Screenshots

Lokasi screenshot: `docs/screenshots/`.

Saat ini belum ada file screenshot aplikasi yang tersimpan di repository. Screenshot aktual perlu diambil langsung dari aplikasi Bloomify yang berjalan, bukan dari gambar AI, mockup, atau gambar stok internet. Daftar screenshot yang perlu ditambahkan:

| No | Nama File | Layar yang Ditampilkan | Status |
|---|---|---|---|
| 1 | `docs/screenshots/01-dashboard.png` | Dashboard | Belum tersedia |
| 2 | `docs/screenshots/02-inventory.png` | Inventory / Inventori Bunga | Belum tersedia |
| 3 | `docs/screenshots/03-catalog.png` | Catalog / Katalog Rangkaian | Belum tersedia |
| 4 | `docs/screenshots/04-order-management.png` | Order Management / Pesanan | Belum tersedia |
| 5 | `docs/screenshots/05-sales-reports.png` | Sales Reports / Laporan Penjualan | Belum tersedia |
| 6 | `docs/screenshots/06-important-date-reminders.png` | Important Date Reminders / Pengingat | Belum tersedia |

Setelah file screenshot asli tersedia, tampilkan gambar menggunakan Markdown image syntax dengan relative path, contoh:

```markdown
![Dashboard Bloomify](docs/screenshots/01-dashboard.png)
```

Panduan lengkap daftar screenshot juga tersedia di [`docs/screenshots/README.md`](docs/screenshots/README.md).

## Project Limitations

- Database bersifat lokal di perangkat (SQLite) dan belum memiliki sinkronisasi cloud, backup otomatis, atau dukungan multi-perangkat.
- Pengingat tanggal penting baru berupa pengingat dalam aplikasi (layar Important Dates dan ringkasan dashboard); belum ada push notification, local notification, atau penjadwal latar belakang.
- Manajemen pelanggan masih terbatas: pelanggan dapat ditambahkan melalui form pengingat tanggal penting, tetapi belum ada layar khusus untuk melihat, mengubah, atau menghapus daftar pelanggan.
- Form buat pesanan mengisi identitas pelanggan secara manual sebagai snapshot; belum memilih pelanggan dari tabel `customers`.
- Aplikasi belum memiliki autentikasi, peran pengguna, atau pembatasan hak akses karena dirancang untuk penggunaan lokal satu pengguna.
- Belum ada integrasi pembayaran online, pengiriman kurir eksternal, atau pencetakan laporan/ekspor PDF dan Excel.
- Tabel `arrangements` memiliki kolom `image_path`, tetapi UI belum menyediakan unggah atau pengelolaan gambar produk.
- Build APK release tidak disertakan di repository karena folder `build/` diabaikan oleh Git.

## APK Release

Untuk membuat APK release, jalankan:

```bash
flutter build apk --release
```

Lokasi output APK:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Folder `build/` diabaikan oleh Git sehingga APK release tidak tersedia di repository GitHub dan perlu dibuild secara lokal.

## Repository & License

- Repository: [https://github.com/JUNKZARD/BLOOMIFY](https://github.com/JUNKZARD/BLOOMIFY)
- Lisensi: belum ditetapkan oleh pemilik project. Repository ini belum memiliki lisensi open-source.
