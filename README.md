# Jam Kerja & Gaji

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
- Ganti password atau keluar: tab **Gaji & rekap**, bagian **Akun**.
- Kalau internet putus, isian tetap tersimpan di perangkat dan dikirim otomatis begitu tersambung lagi.

## Lupa password
Belum ada reset lewat email. Pengelola bisa mereset dari Supabase > SQL Editor:

```sql
update jk.users
set pw = extensions.crypt('passwordbaru', extensions.gen_salt('bf', 10)), fails = 0, locked_until = null
where uname = lower('Nama Orangnya');
```

Lalu beri tahu orangnya password baru itu, dan minta dia menggantinya di bagian **Akun**.

## Catatan
- Project Supabase gratis akan **dijeda kalau tidak dipakai 7 hari**. Kalau aplikasi tidak bisa masuk, buka dashboard Supabase dan tekan **Restore**. Datanya tidak hilang.
- **Baca foto pakai AI (opsional, per orang).** Foto jadwal dan struk dibaca otomatis kalau orangnya menyambungkan AI miliknya sendiri di tab **Gaji & rekap** > **Baca foto pakai AI**: API key Claude (dari platform.claude.com) atau ChatGPT (dari platform.openai.com). Key hanya disimpan di perangkat itu dan dikirim langsung ke Claude/OpenAI, tidak ke Supabase. Biayanya dipotong dari saldo API orang itu sendiri. Tanpa AI, jadwal dan struk tetap bisa diisi manual.
- Struk dengan beberapa barang dipisah jadi beberapa reimburse (fotonya disimpan sekali). Pajak atau biaya lain jadi baris sendiri yang bisa dihapus. Semua isian tetap bisa diubah.
- Password disimpan sebagai hash bcrypt. Setelah 8 kali salah password, akun dikunci 10 menit.
