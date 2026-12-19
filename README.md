<p align="center">
  <img src="assets/images/solea_readme_banner.png" alt="SOLEA — Step into your own story" width="100%" />
</p>

<p align="center">
  <a href="https://flutter.dev/"><img src="https://img.shields.io/badge/Flutter-Web%20%26%20Android-24251F?style=flat-square&logo=flutter&logoColor=E9DFC4" alt="Flutter Web & Android" /></a>
  <a href="https://dart.dev/"><img src="https://img.shields.io/badge/Dart-3.x-24251F?style=flat-square&logo=dart&logoColor=8BC5FF" alt="Dart" /></a>
  <a href="https://firebase.google.com/"><img src="https://img.shields.io/badge/Firebase-Backend-24251F?style=flat-square&logo=firebase&logoColor=FFCA28" alt="Firebase" /></a>
  <img src="https://img.shields.io/badge/Status-In%20Development-24251F?style=flat-square" alt="In development" />
</p>

<h1 align="center">SOLEA</h1>
<p align="center"><strong>A sneaker shopping experience built for everyday movement.</strong></p>
<p align="center">Aplikasi e-commerce sneakers berbasis Flutter (Web &amp; Android) dengan Firebase Authentication, Cloud Firestore, Cloud Functions, chat komunitas, asisten AI, dan panel admin.</p>

<p align="center"><a href="https://solea-store.web.app"><strong>Buka demo → solea-store.web.app</strong></a></p>

---

## The experience

SOLEA dirancang untuk menghadirkan pengalaman belanja sneakers yang sederhana dan modern: menjelajahi katalog, memakai voucher saat checkout, mengobrol dengan komunitas, sampai memantau pesanan dari satu tempat. Di sisi toko, tersedia panel admin untuk mengelola produk, pesanan, diskon, pelanggan, dan moderasi chat.

### 01 / Explore

Jelajahi katalog sneakers, filter berdasarkan kategori (Running, Lifestyle, Basketball, Casual, Outdoor, Training), cari produk, dan urutkan berdasarkan harga atau rating. Tersedia juga mode terang dan gelap.

### 02 / Personalize

Daftar dengan email atau masuk dengan Google, kelola profil beserta foto, simpan beberapa alamat (lengkap dengan peta), dan simpan produk favorit ke wishlist.

### 03 / Shop

Pilih ukuran dan jumlah, kelola keranjang, pakai kode voucher, lalu isi data penerima dan metode pembayaran saat checkout. Pesanan dibuat dan divalidasi lewat Cloud Function.

### 04 / Connect

Gabung chat komunitas, kirim pesan pribadi, tambah teman, tanya asisten AI, atau hubungi admin lewat chat bantuan.

### 05 / Track

Lihat daftar dan status pesanan, serta buka halaman FAQ, layanan, dan kontak jika butuh bantuan.

## Feature overview

| Area | Yang tersedia |
| ---- | ------------- |
| **Account** | Registrasi, login email, login Google, verifikasi email, reset dan ganti password, logout |
| **Discover** | Katalog sneakers, kategori, pencarian, pengurutan, halaman semua produk, dan halaman detail produk |
| **Shopping** | Pilihan ukuran, jumlah, keranjang, wishlist, voucher, dan checkout |
| **Orders** | Pembuatan pesanan lewat Cloud Function dan halaman daftar pesanan |
| **Profile** | Informasi personal, foto profil, buku alamat dengan peta OpenStreetMap, keamanan akun, metode pembayaran, notifikasi, FAQ, dan tentang |
| **Community** | Chat komunitas, pesan pribadi (DM) dengan pengaturan privasi, daftar teman, blokir pengguna, dan laporan konten |
| **AI Assistant** | Asisten chat berbasis Gemini dengan Groq sebagai cadangan |
| **Support** | Halaman layanan, kontak, dan chat bantuan ke admin |
| **Admin** | Dashboard dengan grafik, pesanan, produk, diskon/voucher, pelanggan, serta chat &amp; moderasi (bantuan, pengumuman, laporan) |

## Built with

| Technology | Role |
| ---------- | ---- |
| Flutter + Dart | UI dan logika aplikasi (Web dan Android) |
| Firebase Authentication | Autentikasi pengguna (email dan Google) |
| Cloud Firestore | Data pengguna, produk, voucher, pesanan, dan chat |
| Cloud Functions (Node.js 22) | Pembuatan dan validasi pesanan di sisi server |
| Firebase Hosting | Deployment versi web |
| Gemini / Groq | Jawaban asisten AI, lewat proxy atau API key |
| flutter_map + OpenStreetMap | Peta pada pengisian alamat |

Paket Flutter utama: `firebase_core`, `firebase_auth`, `cloud_firestore`, `cloud_functions`, `dio`, `flutter_chat_ui`, `flutter_map`, `google_fonts`, `cached_network_image`, `lottie`, `flutter_animate`, `shared_preferences`, dan `image_picker`. Daftar lengkap ada di [`pubspec.yaml`](pubspec.yaml).

## Run locally

### Requirements

- Flutter SDK dengan Dart yang memenuhi batas SDK di `pubspec.yaml` (`^3.13.2`)
- Browser modern, misalnya Google Chrome (untuk web)
- Project Firebase dengan Authentication (Email/Password dan Google), Cloud Firestore, dan Cloud Functions aktif
- [Firebase CLI](https://firebase.google.com/docs/cli) untuk deploy
- Node.js 22 jika ingin menjalankan atau men-deploy Cloud Functions

### Setup

```bash
# 1. Clone repo
git clone https://github.com/ThisSyaa/solea.git
cd solea

# 2. Pasang dependensi
flutter pub get

# 3. Jalankan di Chrome
flutter run -d chrome
```

Konfigurasi Firebase ada di `lib/firebase_options.dart` dan menunjuk ke project `solea-store`. Untuk memakai project Firebase sendiri, jalankan ulang `flutterfire configure` agar file ini dan `android/app/google-services.json` ikut diperbarui, lalu sesuaikan `.firebaserc`.

### Konfigurasi asisten AI (opsional)

Asisten AI membaca konfigurasi dari `--dart-define`:

| Variabel | Fungsi |
| -------- | ------ |
| `AI_PROXY_URL` | URL proxy AI. Jika terisi, permintaan lewat proxy sehingga API key tidak ikut ke client |
| `GEMINI_API_KEY` | API key Gemini (dipakai langsung jika tidak memakai proxy) |
| `GROQ_API_KEY` | API key Groq (dipakai langsung jika tidak memakai proxy) |
| `AI_PRIMARY` | Penyedia utama: `gemini` (default) atau `groq` |
| `GEMINI_MODEL` / `GROQ_MODEL` | Mengganti model bawaan |

Contoh:

```bash
flutter run -d chrome \
  --dart-define=AI_PROXY_URL= \
  --dart-define=GEMINI_API_KEY=isi_key_kamu
```

Jangan menaruh API key di kode atau commit. Untuk produksi, gunakan proxy.

### Menjadi admin

Panel admin ada di route `/admin`. Sebuah akun dianggap admin jika ada dokumen di koleksi `admins` di Firestore dengan **ID dokumen = UID pengguna**. Buat dokumen tersebut lewat Firebase Console.

### Katalog produk

Saat aplikasi dibuka, katalog dimuat dengan urutan berikut dan berhenti di sumber pertama yang berhasil:

1. Koleksi `products` di Cloud Firestore
2. File lokal `assets/data/products.json`
3. API [DummyJSON](https://dummyjson.com) (sepatu pria dan wanita)
4. Data cadangan bawaan di `ProductController`

Untuk membuat ulang `assets/data/products.json`, gunakan generator (butuh Node.js 18+ dan API key Unsplash):

```bash
UNSPLASH_ACCESS_KEY=xxxx node tools/generate_products.mjs
```

Opsi yang tersedia: `--provider unsplash|pexels`, `--count 200`, `--out path`, dan `--mock` untuk uji tanpa internet atau API key. Hasilnya deterministik, karena keranjang dan wishlist mencocokkan produk lewat nama.

### Cloud Functions

```bash
cd functions
npm install
npm run serve     # emulator lokal
npm run deploy    # firebase deploy --only functions
```

Function `createOrder` memvalidasi akun (harus login dan email terverifikasi), data penerima, isi keranjang (maksimal 30 item), dan metode pembayaran (`Transfer Bank` atau `E-Wallet`) sebelum pesanan disimpan.

### Testing

```bash
flutter test
```

Pengujian saat ini mencakup perhitungan subtotal keranjang, format Rupiah, dan format tanggal.

## Build &amp; deploy

```bash
# Web
flutter build web
firebase deploy --only hosting

# Index Firestore
firebase deploy --only firestore:indexes

# Android
flutter build apk
```

Hosting memakai folder `build/web` dengan rewrite semua path ke `index.html`, sehingga routing Flutter (misalnya `/product/...` atau `/admin`) tetap berfungsi saat halaman dimuat ulang.

## Project structure

```
lib/
├── controllers/     # Auth, produk, keranjang, wishlist, pesanan, dan chat
├── services/        # Layanan produk, voucher, admin, chat admin, dan asisten AI
├── models/          # Model data: produk, item keranjang, pesanan, voucher, admin
├── core/            # Tema, routing, auth gate, helper, dan komponen bersama
├── views/
│   ├── admin/       # Panel admin: dashboard, pesanan, produk, diskon, pelanggan, moderasi
│   ├── auth/        # Login dan registrasi
│   ├── chat/        # Chat komunitas, DM, dan asisten AI
│   ├── home/        # Home, katalog, pencarian, detail produk, layanan, kontak
│   ├── landing/     # Landing page
│   ├── order/       # Daftar pesanan
│   ├── profile/     # Profil, alamat, keamanan, pembayaran, notifikasi, FAQ
│   └── shopping/    # Keranjang, checkout, dan wishlist
├── firebase_options.dart
└── main.dart

functions/           # Cloud Functions (createOrder)
tools/               # Generator katalog produk
assets/              # Gambar, animasi Lottie, dan data produk (products.json)
android/             # Konfigurasi platform Android
web/                 # Entry point Flutter Web
test/                # Unit test
firebase.json        # Konfigurasi Hosting, Functions, dan Firestore
firestore.indexes.json
solea.apk            # Build APK Android (rilis demo)
pubspec.yaml         # Dependencies dan konfigurasi Flutter
```

## Data di Firestore

Koleksi yang dipakai oleh kode: `users`, `usernames`, `products`, `vouchers`, `admins`, `communityChatRooms`, `communityReports`, `chatSettings`, `adminSupportThreads`, `adminChatMessages`, serta sub-koleksi seperti `orders`, `cart`, `wishlist`, `addresses`, `blockedUsers`, dan `messages`.

## Development notes

- Pembayaran checkout masih berupa simulasi; belum terhubung ke payment gateway.
- File Firestore Security Rules belum disertakan di repo. Karena aplikasi mengakses Firestore langsung dari client, atur Security Rules dengan benar di Firebase Console sebelum dipakai publik, terutama untuk koleksi `admins`, `orders`, dan `vouchers`.
- Kunci di `lib/firebase_options.dart` adalah konfigurasi client Firebase, bukan rahasia, tetapi keamanannya bergantung pada Security Rules dan pembatasan API key di Google Cloud Console.
- Panel admin dibatasi di sisi client lewat pengecekan dokumen `admins/{uid}`. Penegakan akses yang sebenarnya harus dilakukan oleh Security Rules.
- Aplikasi masih dalam tahap pengembangan, sehingga fitur dan struktur data dapat berubah.

---

SOLEA · Sneaker Store · Built with Flutter
