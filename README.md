# UAS Diecast Store

Nama: David Saputra  
NIM: 1123150039  
Video demo: https://youtu.be/XRcS2y7w72g

UTS Diecast Store adalah aplikasi toko diecast berbasis Flutter dan Go. Aplikasi ini memakai Firebase Authentication untuk login, backend Gin untuk validasi token dan API utama, MySQL untuk penyimpanan data, serta OTP email untuk mengamankan proses checkout.

## Struktur Project

```text
UTS_diecast_store/
├── diecast_store/    # Flutter mobile app
└── golang/           # Backend Go, Gin, Firebase Admin, MySQL
```

## Fitur

- Login dan register menggunakan Firebase Authentication.
- Validasi Firebase ID token di backend dan penerbitan JWT aplikasi.
- Dashboard produk dengan daftar, kategori, pencarian, dan detail produk.
- Keranjang belanja dengan tambah, ubah jumlah, hapus item, dan clear cart.
- Checkout order dari item cart.
- OTP email sebelum order dibuat.
- Riwayat pesanan dan detail instruksi pembayaran.
- Role admin untuk membuat, mengubah, dan menghapus produk melalui endpoint backend.

## Tech Stack

### Frontend

- Flutter
- Provider
- Dio
- Firebase Auth
- Google Sign-In
- Flutter Secure Storage

### Backend

- Go
- Gin
- GORM
- MySQL
- Firebase Admin SDK
- SMTP Gmail untuk OTP email

## Prasyarat

- Go SDK
- Flutter SDK
- MySQL atau Laragon
- Firebase project dengan Authentication aktif
- Firebase service account JSON
- Gmail dengan App Password untuk SMTP OTP

## Setup Backend

Masuk ke folder backend:

```bash
cd golang
```

Siapkan file `.env`:

```env
APP_PORT=8081
APP_ENV=development

DB_HOST=localhost
DB_PORT=3306
DB_USER=root
DB_PASSWORD=
DB_NAME=catalog

JWT_SECRET=ganti_dengan_secret_random_panjang
JWT_EXPIRE_HOURS=24

FIREBASE_CREDENTIALS_PATH=./firebase-service-account.json
GOOGLE_APPLICATION_CREDENTIALS=./firebase-service-account.json

SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=email_gmail_kamu@gmail.com
SMTP_PASSWORD=app_password_gmail_16_digit
SMTP_FROM=email_gmail_kamu@gmail.com
SMTP_FROM_NAME=Diecast Store

OTP_EXPIRY_MINUTES=5
```

Simpan file service account Firebase di folder `golang/` dengan nama:

```text
firebase-service-account.json
```

Buat database MySQL:

```sql
CREATE DATABASE catalog;
```

Jalankan backend:

```bash
go run .
```

Saat backend start, GORM akan menjalankan auto migrate untuk tabel user, product, cart, order, order item, dan OTP.

Health check:

```text
GET http://localhost:8081/v1/health
```

## Setup SMTP Gmail

OTP checkout dikirim melalui Gmail SMTP. Gunakan App Password, bukan password akun Gmail biasa.

Langkah ringkas:

1. Aktifkan 2-Step Verification di akun Google.
2. Buka Google Account Security.
3. Buat App Password.
4. Pakai kode 16 digit tersebut sebagai `SMTP_PASSWORD`.
5. Isi `SMTP_USER` dan `SMTP_FROM` dengan alamat Gmail yang sama.

## Setup Flutter

Masuk ke folder aplikasi:

```bash
cd diecast_store
```

Install dependency:

```bash
flutter pub get
```

Jalankan aplikasi:

```bash
flutter run
```

Default API base URL:

- Android emulator: `http://10.0.2.2:8081/v1`
- Platform lain: `http://127.0.0.1:8081/v1`

Base URL bisa dioverride saat run:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8081/v1
```

## Alur Login

1. User login atau register melalui Firebase.
2. Flutter mengambil Firebase ID token.
3. Token dikirim ke backend melalui `POST /v1/auth/verify-token`.
4. Backend memvalidasi token ke Firebase Admin SDK.
5. Backend membuat JWT aplikasi.
6. Flutter menyimpan JWT dan mengirimnya pada endpoint protected.

## Alur Cart dan Checkout

1. User menambahkan produk ke cart.
2. User membuka checkout.
3. User mengisi alamat, catatan, dan metode pembayaran.
4. Flutter meminta backend mengirim OTP email.
5. User memasukkan OTP 6 digit.
6. Flutter mengirim checkout request dengan OTP.
7. Backend memvalidasi cart, stok produk, dan OTP.
8. Backend membuat order, mengurangi stok, dan mengosongkan cart.

## Endpoint Utama

### Auth

```text
POST /v1/auth/verify-token
```

### Product

```text
GET    /v1/products
GET    /v1/products/:id
POST   /v1/products
PUT    /v1/products/:id
DELETE /v1/products/:id
```

Endpoint `POST`, `PUT`, dan `DELETE` membutuhkan role admin.

### Cart

```text
GET    /v1/cart
POST   /v1/cart
PUT    /v1/cart/:id
DELETE /v1/cart/:id
DELETE /v1/cart
```

### OTP

```text
POST /v1/otp/send-email
POST /v1/otp/confirm
```

Untuk checkout, aplikasi memakai `POST /v1/otp/send-email`, lalu kode OTP dikirim bersama request checkout.

### Order

```text
POST /v1/orders/checkout
GET  /v1/orders
GET  /v1/orders/:id
```

Contoh body checkout:

```json
{
  "shipping_address": "Jl. Contoh No. 10, Tangerang",
  "notes": "Kirim sore hari",
  "payment_method": "bank_transfer",
  "otp_code": "123456",
  "otp_type": "email"
}
```

## Catatan Keamanan

- Jangan commit `.env`.
- Jangan commit `firebase-service-account.json`.
- Gunakan `JWT_SECRET` yang panjang dan random.
- Gunakan Gmail App Password untuk SMTP.
- OTP disimpan dalam bentuk hash dan punya masa berlaku.
- Kode OTP lama otomatis tidak berlaku setelah user meminta kode baru.

## Verifikasi

Backend:

```bash
go test ./...
```

Flutter:

```bash
flutter analyze
```
