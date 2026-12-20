# AGENTS.md — Bloomify

Pedoman permanen untuk agent yang bekerja di project ini. Baca seluruh file sebelum
mengubah kode.

## 1. Identitas Project

- Nama: Bloomify — aplikasi manajemen toko bunga.
- Repository: https://github.com/JUNKZARD/BLOOMIFY (remote `origin`).
- Root project Flutter: folder ini (`/home/gungdepandu/BlOOMIFY/bloomify`), yaitu
  folder yang memiliki `pubspec.yaml`. Jalankan seluruh perintah dari sini.
- Folder lain di `/home/gungdepandu/BlOOMIFY` (mis. `bloomify_foundation`) adalah
  materi referensi lama / bukan bagian build aplikasi. Jangan diubah atau dijadikan
  target proses.
- Stack: Flutter + Dart, Riverpod (`flutter_riverpod`), `go_router`, SQLite (`sqflite`),
  `fl_chart` (sudah terpasang, belum dipakai), `flutter_test` + `sqflite_common_ffi`.

## 2. Prinsip Utama

- **CONTINUE THE EXISTING PROJECT. DO NOT RECREATE.**
- **DO NOT DUPLICATE.** Sebelum membuat file baru, cari implementasi yang fungsinya sama.
  Jika sudah ada, gunakan dan kembangkan.
- **DO NOT BREAK WORKING FEATURES.** Jangan hapus/ubah test hanya agar suite lulus.
- **PRESERVE DATABASE AND BUSINESS LOGIC.**
- **MAKE ONLY NECESSARY CHANGES.** Edit minimal dan terarah; jangan menulis ulang file
  hanya untuk perubahan kecil.
- Jangan menjalankan `flutter create`, jangan membuat project bersarang, jangan
  menambahkan state management/router/database alternatif.

## 3. Alur Kerja Wajib

1. **Inspection** — baca implementasi existing yang relevan (lihat peta di bagian 4).
2. **Planning** — jelaskan pendekatan, file yang dibuat/diubah, dan alasannya.
3. **Implementation** — modifikasi minimal, reuse model/service/provider/widget existing.
4. **Testing** — jalankan:
   ```bash
   dart format lib test
   flutter analyze
   flutter test
   ```
5. **Report** — file dibuat/diubah, fitur, test yang dijalankan, hasil, sisa masalah.
   Jangan mengklaim test lulus jika belum benar-benar dijalankan.

## 4. Peta Arsitektur Aktual

```
lib/
  main.dart                       # ProviderScope + BloomifyApp(MaterialApp.router)
  router/app_router.dart          # satu-satunya router (createBloomifyRouter)
  models/                         # representasi data, fromMap/toMap
  services/                       # query SQLite, validasi, transaksi
  providers/                      # Riverpod FutureProvider
  ui/theme/bloomify_theme.dart    # BloomifyTheme (warna & ThemeData)
  ui/screens/                     # 6 screen (lihat bagian 9)
  ui/widgets/                     # komponen reusable
test/
  services/                       # unit + integration (sqflite_common_ffi)
  ui/                             # widget test per screen
  widget_test.dart                # smoke test app + dashboard
```

### Models (jangan duplikasi)
- `Flower`, `Arrangement`, `ArrangementType` (enum + `dbValue`, `minimumLeadTimeHours`,
  `displayName`), `ArrangementFlowerInput`, `ArrangementFlowerItem`, `ArrangementDetail`.
- `Customer`, `ImportantDate` (model sudah ada, belum dipakai service/UI).
- `Order`, `OrderItem`, `OrderItemDetail`, `OrderFlowerRequirement`, `OrderDetail`.
- `OrderStatus`, `DeliveryStatus` (enum + transisi status).
- `OrderDraft` (`OrderItemDraft.catalog`, `OrderItemDraft.customBouquet`,
  `CreateOrderRequest`, `CustomFlowerQuantity`).
- `FlowerSelection`, `BusinessRuleException` (`code`, `message`).
- `SalesReport` (`ReportPeriod`, `DateRange`, `SalesSummary`, `ProductSales`,
  `DailySalesPoint`) dan `DashboardSummary`.

### Services (satu-satunya tempat SQL)
- `DatabaseService` — singleton, `databaseVersion = 2`, `onCreate`, `onUpgrade`, `close`.
- `BusinessRules` — konstanta & fungsi aturan bisnis murni.
- `FlowerService` — CRUD bunga, `adjustStock`, `archiveFlower`, `stock_movements`.
- `CatalogService` — CRUD rangkaian + komposisi (`arrangement_flowers`).
- `OrderService` — `createOrder`, `getAllOrders`, `getOrderById`, `processOrder`,
  `markReady`, `startDelivery`, `markDelivered`, `cancelOrder`.
  Juga `ProcessOrderResult` dan `StockShortage`.
- `ReportService` — laporan penjualan dan ringkasan dashboard (hanya `orders`
  berstatus `completed`, tanggal transaksi `orders.created_at`; total memakai
  `orders.total` sekali per pesanan, produk memakai `order_items.line_total`).

### Providers (Riverpod)
- `databaseProvider` (`FutureProvider<Database>`).
- `flowerServiceProvider`, `flowerListProvider`, `flowerDetailProvider` (family),
  `flowerStockProvider`.
- `catalogServiceProvider`, `arrangementListProvider`,
  `arrangementCatalogDetailsProvider`, `arrangementDetailProvider` (family).
- `orderServiceProvider`, `orderListProvider`, `orderDetailProvider` (family).
- `reportServiceProvider`, `dashboardSummaryProvider`, `salesReportProvider`
  (family per `DateRange`).

### Pola koding yang harus diikuti
- Service menerima `Database` lewat constructor (dan opsional `DateTime Function()? clock`
  untuk test). Jangan akses `DatabaseService.instance` langsung dari service.
- Error aturan bisnis dilempar sebagai `BusinessRuleException(code:, message:)` berbahasa
  Indonesia. `StateError` untuk kondisi "data yang seharusnya ada" (mis. ID tidak ada).
- Semua uang = `int` rupiah. Waktu disimpan sebagai `millisecondsSinceEpoch`.
- Operasi multi-tabel / stok wajib di dalam `_database.transaction((txn) async { ... })`.
- Screen: `ConsumerWidget` / `ConsumerStatefulWidget`, baca service via
  `ref.read(xServiceProvider.future)`, lalu invalidate provider terkait setelah mutasi.
  Pola invalidasi existing:
  - Inventory: `flowerListProvider`, `flowerStockProvider`, `arrangementCatalogDetailsProvider`,
    `flowerDetailProvider(id)`.
  - Catalog: `arrangementListProvider`, `arrangementCatalogDetailsProvider`,
    `arrangementDetailProvider(id)`.
  - Order detail: `orderListProvider`, `orderDetailProvider(id)`, `flowerListProvider`,
    `flowerStockProvider`.
  - Create order: `orderListProvider`.
- Jangan menaruh query SQLite di widget/screen.
- Widget reusable ada di `lib/ui/widgets/` (`SummaryStatCard`, `StateViews`, `formatters.dart`,
  `OrderStatusBadge`, dll). Cek dulu sebelum membuat widget baru.

## 5. Database (SQLite, versi 2)

Tabel: `flowers`, `arrangements`, `arrangement_flowers`, `customers`, `orders`,
`order_items`, `order_item_flowers`, `stock_movements`, `important_dates`.
Index: `idx_orders_status`, `idx_orders_delivery_at`, `idx_order_items_order_id`,
`idx_order_item_flowers_item_id`, `idx_important_dates_customer_id`.

Aturan:
- `PRAGMA foreign_keys = ON` di `onConfigure`.
- Soft delete lewat kolom `is_active`; data historis pesanan dilindungi snapshot
  (`orders.customer_name/phone/address`, `order_items.name_snapshot/unit_price`,
  `order_item_flowers.flower_name_snapshot/stems_required`).
- Jangan ubah nama tabel/kolom atau migration lama. Perubahan schema:
  bump `DatabaseService.databaseVersion`, tambah cabang baru di `onUpgrade`,
  tambah migration test (contoh: group `Database Migration v1 -> v2`).
- `stock_movements.reason` yang dipakai saat ini: `initial_stock`, `order_processed`,
  `order_cancelled`, dan alasan bebas dari `adjustStock`.
- `customers` dan `important_dates` sudah ada di schema & model, tetapi belum ada
  service/UI. `orders.customer_id` saat ini selalu `null` (create order hanya menyimpan
  snapshot nama/telepon).

## 6. Aturan Bisnis (jangan diubah)

| Aturan | Implementasi |
|---|---|
| Harga buket custom = total harga seluruh tangkai + wrapping Rp25.000 | `BusinessRules.calculateCustomBouquetPrice`, `wrappingFee = 25000` |
| Lead time: buket 4 jam, bunga meja 4 jam, papan ucapan 24 jam | `ArrangementType.minimumLeadTimeHours`, `BusinessRules.validateDeliverySchedule` |
| Ongkir ≤10 km Rp15.000, tiap km berikutnya +Rp5.000, km tambahan dibulatkan ke atas | `BusinessRules.calculateShippingFee` |
| Kartu ucapan maks. 150 karakter (hitung grapheme via `characters`) | `BusinessRules.validateGreeting` |
| Stok dikurangi saat `pending -> processing`, atomik, ditolak bila kurang (status `rejected`), tidak boleh dua kali | `OrderService.processOrder` |
| Pembatalan pesanan yang sudah memotong stok mengembalikan stok tepat satu kali | `OrderService.cancelOrder` + cek `stock_movements` `order_cancelled` |
| Laporan hanya menghitung transaksi `completed` | `ReportService` memfilter `status = 'completed'`, memakai `orders.created_at` sebagai tanggal transaksi, total `orders.total` satu kali per pesanan, dan pendapatan produk `order_items.line_total` |
| Transisi status pesanan & pengiriman | `OrderStatus.canTransitionTo`, `DeliveryStatus.canTransitionTo`, `OrderService` |

## 7. Tema & UI

- Warna di `BloomifyTheme`: `dustyRose` `#B96B78`, `warmCream` `#FAF6F0`,
  `sageGreen` `#7C9473`, `pureWhite`, `darkCharcoal`, `mutedCharcoal`, `softBorder`,
  `warningAmber`.
- Material 3, rounded cards (radius 16) dengan border `softBorder`, input radius 12,
  `NavigationBar` bawah. Bahasa UI: Indonesia.
- Jangan mengubah desain global saat hanya menambah satu fitur. Gunakan konstanta
  `BloomifyTheme.*`, jangan hardcode warna baru.

## 8. Dependency

Versi aktual di `pubspec.yaml` (Dart SDK `^3.11.5`):
- `flutter_riverpod ^3.3.2`, `go_router ^17.5.0`, `sqflite ^2.4.2+1`,
  `fl_chart ^1.3.2` (belum dipakai — pakai ini untuk grafik laporan, jangan tambah
  package chart lain), `path ^1.9.1`, `characters ^1.4.1`, `cupertino_icons ^1.0.8`.
- dev: `flutter_test`, `flutter_lints ^6.0.0`, `sqflite_common_ffi ^2.4.0+3`.

Jangan menambah package jika kemampuan sudah tersedia; jangan upgrade dependency massal
tanpa alasan teknis kuat.

## 9. Status Implementasi (audit 2026-12-18)

Sudah terimplementasi:
- Database v2 + migration v1->v2 + test integrasi (FK, rollback, persistensi reopen,
  transisi status & cancel).
- `BusinessRules`, `FlowerService`, `CatalogService`, `OrderService` beserta test.
- Providers Riverpod untuk database, bunga, katalog, pesanan.
- Routing (`go_router`) dengan `ShellRoute` + `NavigationBar` 5 tab:
  `/` Dashboard, `/inventory` Inventori, `/catalog` Katalog, `/orders` Pesanan,
  `/reports` Laporan; di luar shell: `/orders/new` CreateOrder, `/orders/:id` OrderDetail.
- UI: Inventory (CRUD + adjust stok + archive), Catalog (CRUD + komposisi),
  Orders (daftar + filter status), CreateOrder (katalog & buket custom, validasi),
  OrderDetail (proses, ready, kirim, selesai, batal).
- `DashboardScreen`: total penjualan hari ini, transaksi selesai, pesanan pending/
  processing/dalam pengiriman, ringkasan stok bunga, daftar stok menipis, pesanan
  terbaru, dan menu pengelolaan (semua dari SQLite via `dashboardSummaryProvider`).
- `ReportsScreen`: filter Hari Ini, 7 Hari Terakhir, 30 Hari Terakhir, Bulan Ini,
  Rentang Kustom (date range picker), ringkasan pendapatan/transaksi/rata-rata,
  grafik batang `fl_chart`, produk terlaris, dan pendapatan produk tertinggi.
- 77 test lulus, `flutter analyze` bersih (diverifikasi 2026-12-18).

Belum diimplementasikan (jangan diasumsikan ada):
- Manajemen pelanggan (`customers`) dan pengingat tanggal penting (`important_dates`):
  baru model + tabel; belum ada service, provider, UI, atau test.
- `README.md` masih bawaan `flutter create`.
- Build/rilis APK.

## 10. Pola Testing

- Semua test DB memakai `sqflite_common_ffi`: `sqfliteFfiInit()`,
  `databaseFactory = databaseFactoryFfi`, `openDatabase(inMemoryDatabasePath, singleInstance: false,
  version: DatabaseService.databaseVersion, onConfigure: ..., onCreate: DatabaseService.onCreate)`.
- Widget test meng-override `databaseProvider`:
  `ProviderScope(overrides: [databaseProvider.overrideWith((ref) async => db)], child: ...)`
  dan memakai `tester.runAsync(...)` untuk operasi DB nyata.
- Setiap fitur baru wajib punya test (service/integration + widget test bila ada UI).
- Pertahankan seluruh test existing.

## 11. Git & Keamanan

- Branch aktif saat audit: `feat/order-management` (up to date dengan `origin`).
- Dilarang: pindah branch otomatis, hapus commit, `git reset --hard`, `git push --force`,
  `git clean -fd`, merge tanpa instruksi, commit/push tanpa persetujuan pengguna.
- Jangan menimpa uncommitted changes. Periksa `git diff` dan `git status` sebelum selesai.

## 12. Risiko / Catatan Duplikasi

- Jangan membuat `DatabaseService`, `OrderService`, `FlowerService`, `CatalogService`,
  router, atau provider list baru dengan nama lain.
- `Customer` dan `ImportantDate` sudah ada di `lib/models/` dan tabelnya sudah ada —
  buat service baru yang memakainya, jangan bikin model alternatif.
- Laporan penjualan harus memakai data `orders`/`order_items` existing dan aturan
  "hanya `completed`"; jangan membuat tabel ringkasan penjualan duplikat.
- `SummaryStatCard`, `EmptyStateView`/`ErrorStateView` (`state_views.dart`), dan
  `formatRupiah`/`formatDateTime` (`formatters.dart`) sudah ada; pakai ulang untuk
  halaman baru.
