<div align="center">
  <img src="assets/emotion-icon.svg" alt="Emotion Classification Logo" width="110" />
  <h1>Emotion Classification</h1>
  <p>
    Aplikasi mobile berbasis <strong>Flutter</strong> untuk mendeteksi wajah dan mengklasifikasikan 7 ekspresi emosi manusia secara <em>real-time</em> maupun dari gambar galeri, berjalan sepenuhnya secara <em>on-device</em>.
  </p>
</div>

---

## Deskripsi Project

**Emotion Classification** adalah aplikasi klasifikasi ekspresi wajah (*Facial Emotion Recognition*) yang menggabungkan antarmuka modern bertema gelap (*Dark & Electric Lime*) dengan pemrosesan kecerdasan buatan langsung di perangkat (*offline / on-device inference*).

Aplikasi ini menggunakan pipeline dua tahap pada [EmotionClassifierService](lib/services/emotion_classifier_service.dart):
1. **Face Detection & Alignment**: Mendeteksi wajah, *landmark*, dan orientasi kepala secara akurat menggunakan **Google ML Kit Face Detection**.
2. **Emotion Classification**: Mengklasifikasikan potongan wajah (`224×224` RGB) ke dalam **7 kategori emosi** menggunakan model **ResNet-50 TensorFlow Lite** (`emotion_resnet50_optimized.tflite`) yang telah di-*fine-tune* pada dataset **CK+ & RAF-DB**.

---

## Preview Aplikasi

| Splash Screen | Get Started / Onboarding | Home Screen |
| :---: | :---: | :---: |
| <img src="figma/Splash%20Screen.png" alt="Splash Screen" width="240" /> | <img src="figma/Get%20Started.png" alt="Get Started" width="240" /> | <img src="figma/Home.png" alt="Home Screen" width="240" /> |

---

## Fitur Utama

- **Real-time Camera Classification**: Deteksi wajah dan prediksi emosi langsung melalui kamera depan/belakang dengan *confidence score* dan notifikasi *snapshot* otomatis.
- **Upload Foto dari Galeri**: Pilih gambar wajah dari penyimpanan perangkat untuk dianalisis lengkap dengan rincian persentase skor seluruh kelas emosi.
- **7 Kelas Emosi**: Mendukung klasifikasi ekspresi **Angry**, **Disgust**, **Fear**, **Happy**, **Neutral**, **Sad**, dan **Surprise**.
- **On-Device AI Inference**: Seluruh proses deteksi wajah dan inferensi model TFLite berjalan lokal di perangkat tanpa memerlukan koneksi internet.
- **History & Filter Emosi**: Menyimpan riwayat hasil klasifikasi secara lokal lengkap dengan filter berdasarkan kategori emosi.
- **Ringkasan & Info Model**: Menampilkan statistik total pemindaian, rata-rata *confidence*, emosi yang paling dominan, serta informasi model yang digunakan.

---

## Video Demo

Tonton demo penggunaan aplikasi **Emotion Classification** di YouTube:

[![Tonton Video Demo di YouTube](https://img.shields.io/badge/YouTube-Demo%20Aplikasi-FF0000?style=for-the-badge&logo=youtube&logoColor=white)](https://youtu.be/YOUR_YOUTUBE_VIDEO_ID)

> *Catatan: Ganti `YOUR_YOUTUBE_VIDEO_ID` dengan link/ID video demo YouTube Anda.*

---

## Teknologi yang Dipakai

| Kategori | Teknologi / Package |
| :--- | :--- |
| **Framework & Bahasa** | Flutter & Dart SDK (`^3.5.4`) |
| **State Management** | `flutter_riverpod` (`^2.6.1`), `riverpod_annotation` (`^2.6.1`) |
| **Face Detection** | `google_mlkit_face_detection` (`^0.14.0`) |
| **Deep Learning Inference** | `tflite_flutter` (`^0.12.1`) — ResNet-50 TFLite (`emotion_resnet50_optimized.tflite`) |
| **Camera & Image Processing** | `camera` (`^0.11.0+2`), `image_picker` (`^1.1.2`), `image` (`^4.5.2`) |
| **UI & Animasi** | `flutter_animate` (`^4.5.2`), `responsive_framework` (`^1.5.1`), Custom Fonts (`MediaSans`, `Ribeye`) |
| **Penyimpanan Lokal & Format** | `shared_preferences` (`^2.3.3`), `path_provider` (`^2.1.5`), `intl` (`^0.20.2`) |

---

## Cara Instalasi & Menjalankan

### Prasyarat
- **Flutter SDK** (`^3.5.4` atau lebih baru) — pastikan `flutter doctor` berjalan tanpa error.
- **Android Studio / Xcode** untuk build & menjalankan di emulator atau perangkat fisik.
- Disarankan menggunakan **perangkat fisik (Android/iOS)** untuk menguji fitur kamera *real-time* dan Google ML Kit.

### Langkah Instalasi

1. **Clone repository ini:**
   ```bash
   git clone https://github.com/gungzzlee/emotional-faces-classification-app.git
   cd emotional-faces-classification-app
   ```

2. **Install seluruh dependencies:**
   ```bash
   flutter pub get
   ```

3. **Jalankan aplikasi:**
   ```bash
   flutter run
   ```

4. **Build versi release (opsional, contoh Android APK):**
   ```bash
   flutter build apk --release
   ```

---

## Lisensi (LICENSE)

Project ini dilindungi oleh **Non-Commercial Attribution License** — lihat detail lengkap pada file [LICENSE](LICENSE).

Ringkasan ketentuan:
- **Diperbolehkan** untuk keperluan belajar, referensi akademik, dan **portfolio pribadi**.
- **Dilarang keras** digunakan untuk tujuan **komersial** (dijual, dimonetisasi, aplikasi berbayar/iklan, SaaS, atau proyek klien/perusahaan) tanpa izin tertulis dari pemilik hak cipta.
- **Wajib mencantumkan kredit** berupa nama penulis (**Agung Kurniawan**) dan link sumber repository GitHub ini:
  `https://github.com/gungzzlee/emotional-faces-classification-app`
