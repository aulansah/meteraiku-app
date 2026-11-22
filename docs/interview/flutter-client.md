# Persiapan Interview — MeteraiKu App (Flutter)

## Yang dibangun
Klien Flutter untuk seluruh alur: daftar/OTP, verifikasi identitas, PIN, beli e-Meterai, unggah PDF, posisikan
stempel di atas halaman PDF asli, konfirmasi dengan PIN, unduh hasil, dan lihat QR verifikasi. Jalan di Android dan web.

## Keputusan & alasan
- **Satu `ApiClient` terpusat**: semua request lewat satu tempat sehingga penanganan error, timeout, dan refresh token
  konsisten. Widget tidak memanggil `http` langsung.
- **Refresh tunggal**: refresh token di server sekali pakai; kalau dua request 401 bersamaan masing-masing refresh,
  yang kedua gagal dan pengguna ter-logout. Solusi: satu `Future` refresh yang dibagi (`_refreshing ??= …`).
- **`AuthGate` berdasarkan status dari server**: pengguna yang menutup aplikasi di tengah pendaftaran melanjutkan
  dari langkah yang tepat.
- **Koordinat ternormalisasi 0..1** dan zona tanda tangan memakai konstanta yang sama dengan backend.
- **Conditional import** (`pdf_saver.dart`) untuk menyimpan PDF: `dart:io` di mobile, unduh browser di web.
- **`setState`**, bukan state management library: layar kecil dan sebagian besar request/response. Batasannya jelas
  (logika tersebar di widget), rencana pindah ke Riverpod tercatat.

## Bug nyata di proyek ini
- **"Tandai semua dibaca" selalu gagal**: aplikasi memakai `POST`, backend `PATCH`.
- **Saldo tampil "Rp 5"** padahal 5 lembar: satuan tercampur antara klien dan server.
- **Layar posisi hanya kotak kosong** dan selalu halaman 1: tidak merender PDF. Perbaikan: render halaman dengan `pdfx`.
- **OTP dikirim dua kali** saat daftar (register sudah mengirim, lalu layar memanggil `/otp/send` lagi).
- **Idempotency key dibuat ulang setelah PIN salah?** Disengaja: server menolak sebelum menyentuh saldo, jadi aman.
  Tapi setelah timeout kunci **dipertahankan** — hasilnya belum diketahui.
- **`File`/`path_provider` di web** akan gagal saat runtime; diselesaikan dengan conditional import.

## Pertanyaan & contoh jawaban
1. **Bagaimana menangani access token yang kedaluwarsa?**
   `ApiClient` menangkap 401 `UNAUTHORIZED`, memanggil `/auth/refresh` sekali, menyimpan pasangan token baru, lalu
   mengulang request. Bila refresh gagal, token dihapus dan pengguna diarahkan ke Login dengan pesan sesi berakhir.
   Gangguan jaringan saat refresh tidak menghapus sesi.
2. **Kenapa refresh harus "single-flight"?**
   Karena server merotasi refresh token. Dua refresh paralel → yang kedua memakai token yang sudah dicabut → gagal →
   logout palsu. Semua request yang gagal menunggu satu proses refresh yang sama.
3. **Bagaimana mencegah saldo terpotong dua kali saat pengguna menekan tombol dua kali atau koneksi putus?**
   Kunci idempotensi dibuat per niat membubuhkan dan dikirim di header. Retry dengan kunci yang sama mengembalikan
   hasil asli dari server. Kunci baru hanya dibuat setelah server memastikan percobaan ditolak.
4. **Di mana token disimpan dan kenapa?**
   `flutter_secure_storage` (Keystore/Keychain), bukan SharedPreferences, karena token memberi akses ke akun.
5. **Kenapa posisi dikirim 0..1, bukan piksel?**
   Ukuran layar dan resolusi render berbeda-beda; server mengonversi ke ukuran halaman PDF yang sebenarnya.
   Validasi akhir tetap di server.
6. **Apa yang akan Anda perbaiki berikutnya?**
   Pindah ke Riverpod untuk memisahkan logika dari widget, tambah widget test untuk layar stempel dan pembayaran,
   jalankan `flutter analyze` di CI, dan tambah dukungan iOS.
