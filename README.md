# Gaji dihitungin jeff

Aplikasi web untuk mencatat jam kerja, gaji, jadwal, dan reimburse.
Setiap orang membuat akun sendiri (nama + password). Masuk dengan nama dan password yang sama di HP dan komputer, datanya sama.

- Halaman: `index.html` (di-host gratis di GitHub Pages)
- Database dan akun: Supabase (gratis)

## Cara menyiapkan (sekali saja)

### 1. Buat database di Supabase
1. Daftar di <https://supabase.com>, lalu **New project**. Isi nama project (misalnya `jam-kerja`), buat password database (simpan sendiri), pilih region **Southeast Asia (Singapore)**.
2. Tunggu project siap, lalu buka **SQL Editor** > **New query**.
3. Salin seluruh isi file [`supabase.sql`](supabase.sql), tempel, lalu tekan **Run**. Harus muncul "Success".
4. Buka **Project Settings** > **API Keys** (atau **Data API**) dan salin:
   - **Project URL**, contoh `https://abcdefghijkl.supabase.co`
   - **anon public** key, atau **publishable** key (`sb_publishable_...`)

### 2. Sambungkan halaman ke database
Buka [`config.js`](config.js), isi `url` dan `key` dengan dua nilai di atas, lalu simpan (commit).

Dua nilai ini memang boleh terlihat publik. Data tetap aman karena database hanya bisa diakses lewat fungsi yang memeriksa nama, password, dan sesi login. Jangan pernah memasukkan **service_role** / **secret** key ke sini.

### 3. Nyalakan GitHub Pages
Di repo GitHub: **Settings** > **Pages** > Source: **Deploy from a branch** > Branch: `main`, folder `/ (root)` > **Save**.
Setelah 1–2 menit, aplikasinya bisa dibuka di `https://<username>.github.io/jam-kerja/`.

## Cara pakai
- Pertama kali: pilih **Buat akun**, isi nama dan password.
- Di perangkat lain: pilih **Masuk** dengan nama dan password yang sama.
- Gaji per jam, ganti password, dan keluar: tab **Akun**.
- Setiap kali aplikasi dibuka di tab browser baru, harus masuk lagi dengan nama dan password. Selama tab itu masih terbuka (termasuk dimuat ulang), tetap masuk.
- Kalau internet putus, isian tetap tersimpan di perangkat dan dikirim otomatis begitu tersambung lagi.

## Lupa password
Belum ada reset lewat email. Pengelola bisa mereset dari Supabase > SQL Editor:

```sql
update jk.users
set pw = extensions.crypt('passwordbaru', extensions.gen_salt('bf', 10)), fails = 0, locked_until = null
where uname = lower('Nama Orangnya');
```

Lalu beri tahu orangnya password baru itu, dan minta dia menggantinya di tab **Akun**.

## Catatan
- Project Supabase gratis akan **dijeda kalau tidak dipakai 7 hari**. Supaya tidak terjadi, GitHub Actions ([`.github/workflows/keepalive.yml`](.github/workflows/keepalive.yml)) "menyapa" database setiap 2 hari dengan pertanyaan kecil yang tidak mengubah data apa pun. Kalau sapaan itu gagal, GitHub mengirim email ke pemilik repo. Kalau aplikasi tetap tidak bisa masuk ("Tidak ada koneksi internet" padahal internet lancar), buka dashboard Supabase dan tekan **Restore project**. Datanya tidak hilang. Sapaan bisa dijalankan manual di tab **Actions** > **Supabase keepalive** > **Run workflow**.
- Jadwal diisi per hari di tab **Jadwal**: pilih Kerja atau Libur, isi jam mulai dan selesai, dan jam kerjanya dihitung otomatis (bisa diubah). Tombol **Salin jadwal minggu lalu** mengisi seminggu sekaligus. Isian ini hanya untuk minggu yang masih kosong. Setelah disimpan, isiannya tertutup dan jadwal diubah lewat **Jadwal kerjamu** (ketuk harinya).
- Aplikasi tidak memakai foto. Reimburse diisi manual.
- Foto struk dari versi lama masih tersimpan di Supabase, tapi tidak dipakai lagi. Kalau mau menghapusnya, jalankan di SQL Editor: `delete from jk.photos;`
- Password disimpan sebagai hash bcrypt. Setelah 8 kali salah password, akun dikunci 10 menit.
