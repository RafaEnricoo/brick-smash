# Brick Smash — Arcade Edition

Game *brick breaker* bertema luar angkasa yang ditulis dengan **Free Pascal** dan unit `Graph` (16 warna).
Awalnya dibuat sebagai tugas mata kuliah **Algoritma dan Pemrograman** (semester 1), lalu dikembangkan lagi
dengan fisika bola yang halus, power-up, animasi, serta musik dan efek suara yang **disintesis sendiri dari kode**,
tanpa aset gambar atau audio dari luar.

![Beranda](docs/menu.png)

| Bermain | Cara bermain |
|---|---|
| ![Bermain](docs/game.png) | ![Cara bermain](docs/howto.png) |
| **Misi selesai** | **Game over** |
| ![Misi selesai](docs/victory.png) | ![Game over](docs/gameover.png) |

## Fitur

**Permainan**
- **3 sektor** dengan formasi berbeda (planet, alien invader, benteng) dan balok biasa, keras (2 pukulan), serta baja (tak bisa hancur)
- **Fisika bola halus**: laju konstan di semua sudut, kecepatan naik perlahan selama reli, sudut pantul paddle sampai 60° dan ikut terpengaruh gerak paddle, sub-langkah supaya bola cepat tidak menembus balok
- **Efek melesat** saat bola diluncurkan dan hentakan kecil tiap kena paddle
- **Power-up** dari balok: paddle lebar, +1 nyawa, bola lambat, dan **multi-ball** (bola membelah jadi 3); sisa waktunya tampil sebagai lencana berhitung mundur di HUD
- **Sistem combo** sampai x5 dan bonus +1 nyawa tiap sektor bersih
- **Rekor tertinggi** tersimpan otomatis

**Visual & audio**
- Arena angkasa dengan cakrawala planet; bola yang jatuh **menghantam planet**: ledakan, gelombang kejut, dan **kawah permanen** dengan bara yang meredup serta asap tipis
- Beranda animasi: judul tersusun dari balok yang jatuh, planet bercincin dengan efek *scan hologram*, bulan, satelit, UFO, pesawat, asteroid, meteor, nebula, dan transisi *warp*
- HUD bergaya kokpit, layar jeda dengan efek scanline, banner sektor bersih, laporan misi dengan skor yang menghitung naik
- **Musik chiptune & efek suara** dari gelombang kotak/segitiga/noise yang disintesis ke WAV saat pertama dijalankan; musik beranda dan musik bermain berbeda

## Kontrol

| Aksi | Tombol |
|---|---|
| Gerak paddle | `A` / `D`, panah kiri/kanan, atau mouse |
| Luncurkan bola | `Spasi`, panah atas, atau klik kiri |
| Jeda | `P` atau `Esc` |
| Suara on/off | `M` |
| Navigasi menu | Panah atas/bawah + `Enter`, atau klik |

## Menjalankan

Butuh [Free Pascal 3.2+](https://www.freepascal.org/) di Windows.

```bash
cd GUI
fpc BrickSmash_Main.pas
BrickSmash_Main.exe
```

Saat pertama dijalankan, game membuat folder `GUI/sounds/` berisi musik dan efek suara.

## Struktur kode

```
GUI/
├── BrickSmash_Main.pas   # program utama & game loop (~60 FPS)
├── BrickTypes.pas        # konstanta, variabel global, input, double buffering, simpan rekor
├── BrickGameLogic.pas    # level, fisika bola, multi-ball, tabrakan, power-up, HUD, jeda
├── BrickScreens.pas      # beranda, cara bermain, laporan misi (+ semua animasinya)
├── BrickBG.pas           # latar arena: peta latar, cakrawala planet, kawah
├── BrickFX.pas           # sistem partikel
├── BrickGUI.pas          # komponen gambar (panel, teks, tombol)
└── BrickSound.pas        # sintesis WAV, musik via MCI, efek suara via PlaySound
Console/
└── BrickSmash_Console.pas  # versi awal berbasis teks
```

## Catatan teknis

- **Double buffering manual.** Unit `Graph` di Windows menggambar ke layar dan ke bitmap cadangan sekaligus. Selama satu frame, gambar ke layar dialihkan ke kanvas tersembunyi, lalu hasil akhirnya disalin sekali dengan `BitBlt`, jadi tidak ada kedip.
- **Peta latar.** Warna latar setiap piksel disimpan di memori, sehingga objek yang bergerak bisa dihapus dengan memulihkan latar persis seperti semula (bintang, planet, kawah), bukan sekadar dicat hitam.
- **Efek suara tanpa jeda.** Efek suara dimuat ke memori dan diputar asinkron dengan `PlaySound`; lewat MCI, perangkat audio yang sedang menganggur bisa menahan game sampai ±0,5 detik.
- **Tabrakan** bola dengan balok memilih sisi pantul berdasarkan tumpang-tindih terkecil.
- Tombol X jendela ditangani lewat *subclassing* `WM_CLOSE`, karena unit `Graph` tidak menghentikan program saat jendela ditutup.
- Opsi pengembangan: `BrickSmash_Main.exe --screen game|howto|gameover|victory|pause|banner|level3|lose|miss` untuk membuka satu layar langsung (dipakai saat mengambil screenshot).
