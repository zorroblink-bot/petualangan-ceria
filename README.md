# 🎮 Petualangan Ceria (Flutter 2D Platformer)

Game platformer 2D aksi petualangan penuh warna yang dibangun 100% menggunakan **Dart & Flutter CustomPainter** tanpa ketergantungan aset gambar eksternal.

## ✨ Fitur Utama
- **50 Stage Progresif:** 5 tema dunia berbeda dengan panjang stage menantang hingga pertarungan melawan **Bos Final Naga Merah** di Stage 50.
- **Map Dunia Bawah Tanah:** Masuk ke pipa rahasia dengan merunduk untuk menemukan jalur bawah tanah, koin, permata, dan kunci emas.
- **Sistem Misi & Gerbang Boss:** Kumpulkan koin, permata/bintang, dan kunci untuk membuka segel gerbang menuju arena Boss di akhir setiap level.
- **Kotak Senjata & Pertahanan:** Hancurkan kotak kayu untuk mendapatkan upgrade tembakan *Triple Fire*, jamur *Power-Up*, serta perisai pelindung pemantul serangan.
- **Kontrol Mobile Ergonomis:** Stik layar sentuh khusus ponsel Android/iOS dengan ikon penuh tanpa teks, lengkap dengan tombol arah bawah (merunduk).
- **3 Tingkat Kesulitan:** Pilihan tingkat kesulitan **MUDAH**, **SEDANG**, dan **SULIT** di menu utama.

## 📁 Struktur Folder Repository
Susun file-file di repository GitHub Anda seperti berikut:

```text
petualangan_ceria/
├── .github/
│   └── workflows/
│       └── build_apk.yml    # Otomatis build file .apk di tab GitHub Actions
├── lib/
│   └── main.dart            # Kode utama game Flutter
├── .gitignore               # Pengecualian file build sementara
├── pubspec.yaml             # Konfigurasi proyek & dependensi Flutter
└── README.md                # Dokumentasi proyek
```

## 🚀 Cara Menjalankan & Build APK
1. Pastikan **Flutter SDK** sudah terpasang di komputer Anda, lalu jalankan perintah berikut di terminal untuk membuat folder bawaan Android/iOS secara otomatis:
   ```bash
   flutter create .
   flutter pub get
   flutter run
   ```
2. **Build APK Otomatis lewat GitHub:** Setelah semua file di atas di-upload ke GitHub, buka tab **Actions** pada repository Anda—GitHub akan otomatis mengompilasi file `app-release.apk` yang siap diunduh dan diinstal di ponsel Android!