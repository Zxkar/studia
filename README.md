# Studia

Aplikasi Flutter untuk Android. Pengguna mengelola perkuliahan per mata kuliah, mencari waktu belajar, membuat catatan, mengimpor tugas simulasi dan menjalankan sesi fokus bersama Moka. Antarmuka Indonesia dan Inggris. Proyek akhir Soal A, Bab XIV.

## Tim
Koordinasi dan integrasi — Alexander Zulfakar. Nama anggota lain, peran yang benar-benar dikerjakan dan tautan commit diisi oleh tim saat integrasi. Rencana pembagian meliputi jadwal dan SQLite, catatan dan API, cloud dan pengujian. Jangan mengatribusikan kode yang tidak dikerjakan anggota.

## Menjalankan
Gunakan Flutter stable (diuji 3.47.4), JDK 17 atau JBR Android Studio dan SDK Android 36. Aplikasi Android id.studia.studia. Dari direktori pubspec.yaml jalankan flutter pub get. Unduh android/app/google-services.json untuk aplikasi terdaftar melalui pengelola proyek, atau jalankan flutterfire configure --project=studia-planner-241011064 --platforms=android --android-package-name=id.studia.studia. Periksa firebase.json tetap mengacu ke firestore.rules. Konfigurasi klien sengaja tidak ada di ZIP sumber. Jalankan flutter devices lalu flutter run -d ID_PERANGKAT. Untuk profil lokal pilih Gunakan profil lokal dan beri nama pada teman belajar. Profil lokal satu perangkat merupakan profil bersama, tidak otomatis dimigrasi ke akun.

## Peta kode
- lib/main.dart menginisialisasi Firebase, AuthGate, StreamBuilder, notifikasi dan navigasi.
- lib/data.dart menyimpan model Todo, ApiService, Settings, Planner, database dan sinkronisasi.
- lib/ui.dart menyediakan editor dan komponen bersama. lib/planner.dart memuat beranda, pencarian, catatan, agenda, kursus dan inbox.
- lib/play.dart memuat fokus, statistik, quest dan koleksi. assets berisi render konsep statis. tool/pack.dart hanya diperlukan bila memproses ulang lembar aset Studia/Design/Moka.

## Data dan perilaku
GET dan POST https://jsonplaceholder.typicode.com/todos menggunakan timeout 12 detik. POST mengirim judul sintetis Studia demo. Impor menyimpan data lokal. JSONPlaceholder tidak menyimpan POST secara permanen.
SQLite studia.db memiliki tabel tasks, schedules dan records. Kolom uid, id, payload JSON, updated berupa mikrodetik, pending 0 atau 1. Kunci gabungan uid dan id. Penghapusan menulis tombstone. Filter mata kuliah terakhir per UID, tema, bahasa dan profil lokal memakai shared_preferences.
Firestore users/{uid}/items/{id} menyimpan kind, id, updated dan properti dokumen. Task memakai due (epoch ms), minutes, priority, course, steps, checked, remind dan done. Schedule memakai day (1–7), start dan end (menit), room dan course. Note memakai detail, course dan pinned. Event menyimpan xp, sparks, time, minutes. Perubahan terbaru berdasarkan jam perangkat menang. Antrean dicoba lagi selama sesi aktif. Jam antardevice dan pembelian serentak perlu verifikasi lanjutan. Data lokal tidak dienkripsi oleh aplikasi.
Auth menggunakan email dan sandi. Aktifkan penyedia Email/Password di Firebase Console. Rules membatasi items dan devices berdasarkan UID. Uji pemilik dan pengguna kedua dengan Rules Playground. Uji emulator terpisah melalui firebase emulators:exec --only auth,firestore --project demo-studia "python tool/rules_test.py".

## Pengingat di lingkungan tepercaya
Pilih Saya → Aktifkan pengingat di akun cloud. Token disimpan di users/{uid}/devices/{deviceId}. Jangan membagikan token. backend/reminders.mjs adalah contoh worker server, bukan bagian APK. Gunakan Node dan Application Default Credentials di lingkungan tepercaya. Jalankan npm install di backend lalu npm run check untuk dry run. Admin harus memverifikasi perangkat secara independen dan menulis digest SHA-256 heksadesimal token ke users/{uid}/approvedDevices/{deviceId}.digest. Klien tidak bisa menulis persetujuan. Perbarui persetujuan saat rotasi token. Atribut en dan quiet opsional di devices, default Indonesia dan jam tenang 22–07 WITA. Setelah pengujian, jalankan npm run send tiap menit dari scheduler server yang disetujui. Worker menghindari duplikat melalui dispatch dan menandai kegagalan untuk diperiksa. Tidak ada scheduler berbayar atau service account dalam paket. Jangan gunakan worker contoh untuk produksi tanpa kontrol tingkat pengiriman dan pemantauan.

## Pengujian
flutter analyze
flutter test --coverage
flutter test integration_test/studia_test.dart -d ID_PERANGKAT

Gunakan instalasi uji berbahasa Indonesia tanpa sesi akun pribadi. Integration test membuat profil lokal dan satu tugas, lalu memeriksa SQLite dan navigasi. Tes tersebut tidak menguji Firebase. Bukti QA terpisah dari kode. Catatan jumlah tes dan batasan ada di paket serah terima.

## Rilis
Buat upload keystore latihan masing-masing di luar repo. android/key.properties lokal memuat storeFile (path absolut dengan slash), storePassword, keyPassword dan keyAlias. Jalankan flutter build apk --release --target-platform android-arm64 dan flutter build appbundle --release sesudah pemeriksaan lulus. APK arm64 menarget perangkat uji. Jika mengganti kunci, gunakan perangkat uji terpisah agar data pengguna tidak terhapus.
Tidak menyertakan .jks, key.properties, akun layanan, token, log atau credential admin di Git. Repositori dan tag versi dikelola tim.

## Sumber
Modul praktikum 0–12 dan soal akhir Flutter 2026/2027. OpenAI Codex membantu perancangan, implementasi, dokumentasi dan pengujian. Visual Moka dari eksplorasi OpenAI imagegen bersama tim. JSONPlaceholder menyediakan data simulasi.

## Versi 1.1

Buka Saya → Buka demo untuk meninjau jadwal, tugas, catatan dan progres contoh di memori. Tombol kembali dari beranda demo akan menutup sesi. Pilihan tema dan bahasa tetap berlaku untuk aplikasi. Gunakan data contoh saat presentasi.

Pengujian yang dijalankan mencakup 32 tes Flutter, termasuk dua pengujian layar 320 × 640 dalam bahasa Indonesia dan Inggris. Tes cloud Android memakai akun Firebase sementara. Jalankan hanya di instalasi khusus QA yang belum masuk akun. Tes ini menulis ke Firebase, menonaktifkan koneksi SDK Firestore untuk sementara, memeriksa antrean SQLite, membaca langsung dari server sesudah sinkronisasi dan membersihkan akun. Lihat Uji-Android.md di paket dokumen.


## Versi 1.3.0+5

Node.js dan firebase-tools global diperlukan pada laptop operator. Setelah firebase login untuk proyek Studia, jalankan npm start dari folder backend untuk mengaktifkan pengiriman berkala selama proses berjalan. Di Windows gunakan .\backend\worker.ps1 start dari root aplikasi untuk menjalankan proses di latar belakang. Gunakan status atau stop di tempat start untuk memeriksa atau menghentikannya. Jalankan hanya satu worker. Aktifkan pengingat di aplikasi saat worker berjalan agar verifikasi perangkat dapat selesai. Simpan kredensial hanya di laptop operator.

Dari backend, npm test menguji kebijakan dan pengiriman simulasi. node rules-check.mjs menguji aturan aktif. Perintah node dispatcher.mjs hanya memeriksa kelayakan. Opsi --send mengirim pengingat sungguhan ke perangkat terverifikasi yang memilih ikut.
