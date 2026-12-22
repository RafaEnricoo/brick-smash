<div align="center">

# Brick Smash — Arcade Edition

**Game *brick breaker* bertema luar angkasa, ditulis dengan Free Pascal dan unit `Graph`.**

![Free Pascal](https://img.shields.io/badge/Free%20Pascal-3.2.2-1E3A8A)
![Platform](https://img.shields.io/badge/platform-Windows-0078D6)
![Graphics](https://img.shields.io/badge/graphics-Graph%20unit%20(16%20warna)-0E7490)
![Assets](https://img.shields.io/badge/aset%20eksternal-tidak%20ada-16A34A)

![Beranda](docs/menu.png)

</div>

> **English summary.** A space-themed brick breaker written in Free Pascal using only the 16-colour `Graph` unit.
> It features smooth vector-based ball physics, multi-ball and timed power-ups, a fully animated main menu,
> planet-impact effects with persistent craters, and chiptune music & sound effects that are synthesized from code
> at first launch — no external image or audio assets. It started as a first-semester *Algorithms & Programming*
> assignment and was later rebuilt into a polished arcade game.

## Daftar isi

- [Tentang proyek](#tentang-proyek)
- [Galeri](#galeri)
- [Fitur](#fitur)
- [Cara bermain](#cara-bermain)
- [Instalasi & menjalankan](#instalasi--menjalankan)
- [Struktur proyek](#struktur-proyek)
- [Arsitektur & catatan teknis](#arsitektur--catatan-teknis)
- [Opsi pengembangan](#opsi-pengembangan)
- [Pemecahan masalah](#pemecahan-masalah)
- [Riwayat pengembangan](#riwayat-pengembangan)
- [Pembuat](#pembuat)

## Tentang proyek

Brick Smash berawal dari tugas mata kuliah **Algoritma dan Pemrograman** (semester 1): sebuah game breakout
berbasis teks di konsol (masih tersedia di folder [`Console/`](Console)). Versi GUI-nya kemudian dikembangkan
ulang dengan tujuan membuktikan bahwa game yang terasa modern tetap bisa dibuat dengan perkakas yang sangat
sederhana, yaitu unit `Graph` bawaan Free Pascal dengan palet 16 warna, tanpa engine, tanpa library grafis
tambahan, dan tanpa satu pun file gambar atau audio dari luar.

Semua yang terlihat dan terdengar dibuat oleh kode: planet dan nebula digambar dengan *dithering*, judul disusun
dari balok, dan musik chiptune disintesis dari gelombang kotak, segitiga, dan *noise* ke file WAV.

## Galeri

| Bermain | Cara bermain |
|---|---|
| ![Bermain](docs/game.png) | ![Cara bermain](docs/howto.png) |
| **Misi selesai** | **Game over** |
| ![Misi selesai](docs/victory.png) | ![Game over](docs/gameover.png) |

## Fitur

### Permainan
- **3 sektor** dengan formasi balok berbeda dan tingkat kesulitan yang naik bertahap.
- **Fisika bola berbasis vektor**: laju konstan di semua sudut, kecepatan naik perlahan selama reli, dan
  sub-langkah per frame supaya bola cepat tidak menembus balok.
- **Pantulan paddle sampai 60°** sesuai titik kena, ditambah sedikit pengaruh arah gerak paddle.
- **Efek melesat**: bola dilontarkan lebih cepat saat diluncurkan, lalu melambat halus ke laju normal.
- **4 power-up**, termasuk **multi-ball**; durasi power-up aktif tampil sebagai lencana berhitung mundur di HUD.
- **Sistem combo** sampai ×5 dan bonus nyawa tiap sektor dibersihkan.
- **Rekor tertinggi** tersimpan otomatis di samping file program.

### Visual
- **Arena angkasa** dengan bintang berkelip dan cakrawala planet beratmosfer.
- **Tabrakan planet**: bola yang jatuh menghantam permukaan planet dengan ekor api, ledakan, dan gelombang
  kejut, lalu meninggalkan **kawah permanen** dengan bara yang meredup dan asap tipis.
- **Beranda animasi**: judul tersusun dari balok yang jatuh, planet bercincin dengan efek *scan hologram*,
  bulan dan satelit, UFO dengan sinar penarik, pesawat berasap, asteroid berputar, hujan meteor, nebula,
  dan transisi *warp* saat misi dimulai.
- **HUD bergaya kokpit**, layar jeda dengan efek *scanline*, banner sektor bersih, dan laporan misi dengan
  skor yang dihitung naik.
- Tanpa kedip berkat *double buffering* manual (lihat [catatan teknis](#arsitektur--catatan-teknis)).

### Audio
- **Musik chiptune** berbeda untuk beranda dan saat bermain, berulang tanpa jeda.
- **12 efek suara** (pantulan, balok pecah, power-up, naik level, dan lainnya) diputar asinkron dari memori.
- Semua audio disintesis dari kode saat pertama dijalankan; bisa dimatikan kapan saja dengan `M`.

## Cara bermain

Luncurkan bola dari kapal, pantulkan dengan paddle, dan hancurkan semua balok di tiap sektor.
Jangan biarkan bola jatuh ke planet: setiap bola yang jatuh mengurangi satu nyawa.

### Kontrol

| Aksi | Tombol |
|---|---|
| Gerak paddle | `A` / `D`, panah kiri/kanan, atau mouse |
| Luncurkan bola | `Spasi`, panah atas, atau klik kiri |
| Jeda | `P` atau `Esc` |
| Suara on/off | `M` |
| Navigasi menu | Panah atas/bawah + `Enter`, atau klik |

### Aturan & skor

| Aturan | Nilai |
|---|---|
| Nyawa awal | 3 (maksimum 3) |
| Skor balok | 10–60 poin tergantung baris (baris atas lebih tinggi) × nomor sektor × pengali combo |
| Combo | Pengali naik setiap 3 balok berturut-turut tanpa menyentuh paddle, maksimum ×5 |
| Balok keras | Retak di pukulan pertama (+5 poin), pecah di pukulan kedua |
| Sektor bersih | +1 nyawa (jika belum penuh) |
| Multi-ball | Nyawa hanya berkurang ketika bola **terakhir** jatuh |

### Sektor

| Sektor | Formasi | Ciri |
|---|---|---|
| 1 | Planet | Balok biasa berbentuk heksagon |
| 2 | Alien invader | Inti balok keras di tengah formasi |
| 3 | Benteng | Dinding balok keras dan rintangan balok baja |

### Power-up

Kapsul berpeluang jatuh dari balok yang pecah. Tangkap dengan paddle untuk mengaktifkannya.

| Kapsul | Efek |
|---|---|
| `W` (cyan) | Paddle 1,5× lebih lebar selama 12 detik |
| `+` (magenta) | +1 nyawa, atau +250 skor jika nyawa penuh |
| `S` (biru) | Bola melambat selama 10 detik |
| `x3` (kuning) | Multi-ball: bola membelah menjadi 3 |

## Instalasi & menjalankan

### Prasyarat
- Windows 10 atau 11
- [Free Pascal 3.2+](https://www.freepascal.org/download.html) (target `i386-win32`, sudah termasuk unit `Graph`)

### Langkah

```bash
git clone https://github.com/RafaEnricoo/brick-smash.git
cd brick-smash/GUI
fpc BrickSmash_Main.pas
BrickSmash_Main.exe
```

Saat pertama dijalankan, game membuat folder `GUI/sounds/` berisi musik dan efek suara hasil sintesis
(beberapa detik), serta file rekor `brick_highscore.dat`. Keduanya tidak dimasukkan ke repositori.

Versi konsol (versi awal semester 1) dapat dijalankan dengan cara yang sama dari folder `Console/`:

```bash
cd Console
fpc BrickSmash_Console.pas
BrickSmash_Console.exe
```

## Struktur proyek

```
brick-smash/
├── GUI/
│   ├── BrickSmash_Main.pas    # program utama, game loop ~60 FPS, alur layar
│   ├── BrickTypes.pas         # konstanta, variabel global, input, double buffering, rekor
│   ├── BrickGameLogic.pas     # level, fisika bola, multi-ball, tabrakan, power-up, HUD, jeda
│   ├── BrickScreens.pas       # beranda, cara bermain, laporan misi beserta animasinya
│   ├── BrickBG.pas            # latar arena: peta latar, cakrawala planet, kawah
│   ├── BrickFX.pas            # sistem partikel
│   ├── BrickGUI.pas           # komponen gambar dasar (panel, teks, tombol)
│   └── BrickSound.pas         # sintesis WAV, musik via MCI, efek suara via PlaySound
├── Console/
│   └── BrickSmash_Console.pas # versi awal berbasis teks
└── docs/                      # screenshot untuk README
```

## Arsitektur & catatan teknis

- **Game loop tetap.** Setiap frame berjalan dengan urutan input → fisika → efek → gambar → HUD, lalu
  menunggu sisa waktu agar kecepatan permainan sama di semua komputer (~60 FPS).
- **Double buffering manual.** Unit `Graph` di Windows menggambar ke layar dan ke bitmap cadangan sekaligus.
  Selama satu frame, gambar ke layar dialihkan ke kanvas tersembunyi, lalu hasil akhirnya disalin sekali dengan
  `BitBlt`. Animasi panjang (misalnya tabrakan planet) dibuffer per frame-nya sendiri.
- **Peta latar.** Warna latar setiap piksel disimpan di memori. Objek bergerak dihapus dengan memulihkan latar
  persis seperti semula (bintang, planet, kawah), bukan dicat hitam; kawah ditulis langsung ke peta ini sehingga
  permanen sampai sektor berganti.
- **Redraw parsial.** Hanya bagian yang berubah yang digambar ulang (bola, paddle, partikel, HUD bila berubah),
  sehingga arena penuh tidak perlu digambar ulang setiap frame.
- **Fisika.** Posisi disimpan sebagai bilangan pecahan dengan arah vektor satuan dan laju terpisah. Tabrakan
  dengan balok memilih sisi pantul berdasarkan tumpang-tindih terkecil; arah yang terlalu datar dikoreksi.
- **Multi-ball.** Bola tambahan disimpan sebagai salinan status dan bergiliran memakai rutin fisika yang sama;
  semua bola dihapus lebih dulu sebelum digambar agar tidak saling menghapus.
- **Audio.** Musik diputar lewat MCI tipe `mpegvideo` dengan `repeat` agar berulang mulus. Efek suara dimuat ke
  memori dan diputar asinkron dengan `PlaySound`, karena pemutaran lewat MCI saat perangkat audio menganggur
  dapat menahan game hingga ±0,5 detik.
- **Input.** Keyboard dibaca dengan `GetAsyncKeyState`, karena `ReadKey` dari unit `Crt` dapat menggantung
  di jendela `Graph`. Navigasi menu memakai deteksi tepi dengan *auto-repeat*.
- **Menutup jendela.** Tombol X ditangani dengan *subclassing* `WM_CLOSE`, karena unit `Graph` tidak
  menghentikan program saat jendelanya ditutup.

## Opsi pengembangan

Satu layar dapat dibuka langsung untuk pengujian atau pengambilan screenshot:

```bash
BrickSmash_Main.exe --screen <nama>
```

| Nama | Layar |
|---|---|
| `game` | Mode demo: paddle mengikuti bola otomatis |
| `miss` | Mode demo: paddle menghindari bola (menguji animasi tabrakan planet) |
| `howto` | Cara bermain |
| `pause` | Layar jeda |
| `banner` | Banner sektor bersih |
| `level3` | Formasi sektor 3 |
| `lose` | Animasi tabrakan planet |
| `gameover` / `victory` | Laporan misi |

## Pemecahan masalah

| Masalah | Solusi |
|---|---|
| Kompilasi gagal dengan *error code 5* | Game masih berjalan dan file `.exe` terkunci. Tutup game lalu kompilasi ulang. |
| Tidak ada suara | Tekan `M` (mungkin sedang mute). Bila masih sunyi, hapus folder `GUI/sounds/` agar dibuat ulang. |
| Latar jendela tampak transparan | Disebabkan aplikasi kustomisasi jendela (mis. mod *translucent windows*). Kecualikan `BrickSmash_Main.exe` di aplikasi tersebut. |
| Rekor ingin diulang dari nol | Hapus `GUI/brick_highscore.dat`. |

## Riwayat pengembangan

1. **Versi konsol** — tugas semester 1: paddle, bola, dan 5 baris balok dalam mode teks.
2. **Versi GUI awal** — dipindahkan ke unit `Graph` dengan tampilan dasar.
3. **Arcade Edition** — dibangun ulang dengan tema luar angkasa: fisika vektor, power-up dan multi-ball,
   beranda animasi, tabrakan planet dengan kawah, double buffering, serta musik dan efek suara hasil sintesis.

## Pembuat

| | |
|---|---|
| **Nama** | Muhammad Rafa Enrico |
| **Program studi** | Teknologi Rekayasa Komputer, Politeknik Negeri Semarang |
| **GitHub** | [@RafaEnricoo](https://github.com/RafaEnricoo) |
| **LinkedIn** | [muhammad-rafa-enrico](https://www.linkedin.com/in/muhammad-rafa-enrico) |

Proyek ini dibuat untuk mata kuliah Algoritma dan Pemrograman (semester 1),
lalu dikembangkan lebih lanjut sebagai proyek portofolio.
