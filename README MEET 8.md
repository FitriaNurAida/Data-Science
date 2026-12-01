# Pertemuan 8 — Time Series Analytics

Materi pertemuan kedelapan mata kuliah Data Science: mengubah data transaksi menjadi deret waktu harian, lalu meramal jumlah transaksi 7 hari ke depan dengan Time Series Regression, ARIMA(X), dan SARIMA(X).

| File | Isi |
|---|---|
| `README MEET 8.md` | Metadata dataset, langkah, dan hasil (dokumen ini) |
| `08a_Pengenalan_Time_Series_Analytics.pptx` | Slide konsep dasar untuk pemula (24 slide): regular/irregular, komponen, lag, autokorelasi, ACF/PACF, stasioneritas, white noise, peta model |
| `08b_Evaluasi_Model_Time_Series.pptx` | Slide evaluasi model deret waktu (17 slide): split menurut waktu, baseline, MAE/RMSE/MAPE/MASE, rolling origin, coverage, diagnostik residual |
| `08_Time_Series_Analytics.pptx` | Slide praktik RetailKu (22 slide, dengan catatan pembicara) |
| `08_Time_Series_Analytics.ipynb` | Notebook praktik untuk Google Colab |
| `transaksi_harian.csv` | Dataframe harian hasil preprocessing (dibuat ulang oleh notebook) |
| `m8_01` … `m8_05` `.png` | Ilustrasi alur kode untuk blok-blok utama notebook |

Struktur repositori yang diasumsikan notebook:

```
data/
└── online_retail_II 2.xlsx - Year 2010-2011.csv   <- dipakai Pertemuan 1 dan 8
pertemuan-08/
├── README.md
├── 08_Time_Series_Analytics.pptx
└── 08_Time_Series_Analytics.ipynb
```

---

## Dataset

Dataset yang sama dengan **Pertemuan 1**: Online Retail II, sheet *Year 2010-2011*. Dalam business case, toko ini disebut **RetailKu** (nama fiktif, data asli).

### Informasi umum

| Atribut | Nilai |
|---|---|
| Nama dataset | Online Retail II |
| Sumber | UCI Machine Learning Repository, dibuat oleh Daqing Chen |
| Halaman dataset | https://archive.ics.uci.edu/dataset/502/online+retail+ii |
| DOI | 10.24432/C5CG6D |
| Lisensi | CC BY 4.0 |
| File masukan | `online_retail_II 2.xlsx - Year 2010-2011.csv` (541.910 baris, 1 Des 2010 08.26 – 9 Des 2011 12.50) |
| Lokasi bawaan di Drive | `UNIPA 2026/Meet 8/` (variabel `FOLDER`); file transaksi disalin dari folder Meet 1 |
| Target | `Jumlah_Transaksi`: jumlah invoice unik per hari |

### Preprocessing: dari transaksi ke data harian

| Langkah | Hasil |
|---|---|
| 1. Buang duplikat, ambil `Quantity > 0` dan `Price > 0` (sama dengan Pertemuan 1) | 524.879 baris penjualan |
| 2. `Revenue = Quantity × Price`, `Tanggal = InvoiceDate.dt.normalize()` | kolom baru |
| 3. `groupby("Tanggal")`: `Jumlah_Transaksi` (invoice unik), `Jumlah_Pelanggan` (CustomerID unik), `Revenue` | 305 hari yang ada transaksinya |
| 4. `reindex` ke semua tanggal, hari tanpa transaksi diisi 0 | 374 hari (1 Des 2010 – 9 Des 2011) |
| 5. Kolom `Hari`, `Buka` (0/1), `Libur` (tutup selain Sabtu) | disimpan sebagai `transaksi_harian.csv` |

**Kamus data `transaksi_harian.csv`**

| Kolom | Tipe | Keterangan |
|---|---|---|
| `Tanggal` | Tanggal | Satu baris per hari kalender |
| `Jumlah_Transaksi` | Angka | Jumlah invoice penjualan unik hari itu (0 jika tutup) |
| `Jumlah_Pelanggan` | Angka | Jumlah `CustomerID` unik (transaksi tanpa ID tidak terhitung) |
| `Revenue` | Angka (£) | Total `Quantity × Price` |
| `Hari` | Teks | Senin … Minggu |
| `Buka` | 0 / 1 | 1 jika ada transaksi |
| `Libur` | 0 / 1 | 1 jika tutup dan bukan hari Sabtu |

**Hari tanpa transaksi: 69 hari.** Semua **53 hari Sabtu** (toko tidak menerima pesanan hari Sabtu) dan **16 hari libur**: 24 Des 2010 – 3 Jan 2011 (kecuali Sabtu), 22 Apr (Jumat Agung), 24–25 Apr (Paskah), 29 Apr (pernikahan kerajaan), 2 Mei, 30 Mei, dan 29 Agustus 2011 (*bank holiday*).

**Rentang yang dimodelkan:** 1 Des 2010 – 4 Des 2011 (369 hari). Data 9 Desember hanya sampai pukul 12.50, jadi 5–8 Desember disimpan untuk cek kenyataan.

**Keterbatasan.** Data hanya satu tahun, jadi pola tahunan (musim ramai Sep–Nov) belum pernah terlihat oleh model sebelum terjadi. Musiman yang dimodelkan adalah pola **mingguan (s = 7)**.

---

## Hasil

### 1. Pola deret waktu

- Rata-rata transaksi per hari buka per bulan: Des 2010 78 · Jan 45 · Feb 46 · Mar 54 · Apr 59 · Mei 67 · Jun 59 · Jul 57 · Agu 52 · **Sep 71 · Okt 78 · Nov 106**.
- Pola mingguan (rata-rata per hari buka, Des 2010 – Agu 2011): Senin 57,7 · Selasa 59,8 · Rabu 60,7 · **Kamis 70,4** · Jumat 55,9 · Sabtu 0 · Minggu 36,6.

### 2. Cara evaluasi

- Data latih awal (membangun dan memeriksa model, memilih order dengan AIC): 1 Des 2010 – 31 Agu 2011 (274 hari).
- **Evaluasi bergulir**: setiap Senin dari 5 Sep sampai 28 Nov 2011 (13 minggu), model dilatih ulang dengan semua data sampai Minggu kemarin, lalu meramal 7 hari.
- Ukuran: MAE dan MAPE per hari buka (Sabtu tidak dihitung), serta rata-rata selisih total mingguan (%).

### 3. Time Series Regression (`smf.ols`, data latih awal)

Rumus: `Jumlah_Transaksi ~ tren + C(Hari) + Libur` dengan `statsmodels.formula.api`; `Hari` berupa kategori dengan Senin sebagai pembanding. R² = 0,721 (adjusted 0,713), F-statistic 85,7 (p ≈ 10⁻⁶⁹). Untuk ARIMAX/SARIMAX, dummy yang sama dibuat manual karena `SARIMAX` tidak punya versi rumus.

| Koefisien | Nilai | p-value |
|---|---|---|
| `Intercept` | 58,2 | < 0,001 |
| `tren` | −0,007 per hari | 0,55 |
| `C(Hari)[T.Kamis]` | +12,8 | < 0,001 |
| `C(Hari)[T.Minggu]` | −19,3 | < 0,001 |
| `C(Hari)[T.Sabtu]` | −57,3 | < 0,001 |
| `Libur` | −54,8 | < 0,001 |

Residual: Ljung-Box (lag 7) p = 9 × 10⁻⁴¹, Durbin-Watson **0,89** → galat berautokorelasi.

Uji ADF: deret asli dan semua versi differencing memberi p < 0,001 (ADF tertipu pola Sabtu-nol dan libur); grafik dipakai untuk memutuskan `d = 1`, `D = 1`, `s = 7`.

### 4. Keluarga ARIMA (order dipilih dengan AIC di data latih awal)

| Model | Order | Exog | AIC |
|---|---|---|---|
| ARIMA | (2,1,2) | — | 2.554,5 |
| ARIMAX | (0,1,2) | dummy hari + `Libur` | — |
| SARIMA | (2,1,0)(1,1,1)₇ | — | 2.252,7 |
| SARIMAX | (0,1,2)(1,1,1)₇ | `Libur` | **2.133,7** |

- Order SARIMAX dicari ulang dengan `Libur` sebagai exog, karena tanpa `Libur` hari-hari libur bernilai nol mendistorsi pilihan order.
- Koefisien `Libur` di SARIMAX: **−47,8** transaksi (p < 0,001).
- Residual SARIMAX: Ljung-Box p = 0,034 (lag 7) dan 0,015 (lag 14). Autokorelasi besar sudah tertangkap, sisa kecil masih ada.

### 5. Evaluasi bergulir 13 minggu (Sep–Nov 2011)

| Model | MAE | MAPE harian | Meleset mingguan | vs naive (MAPE) |
|---|---|---|---|---|
| **SARIMAX** | **14,4** | **18,4%** | 10,8% | **+8,2%** |
| ARIMAX | 15,4 | 18,7% | **10,2%** | +6,6% |
| Naive (minggu lalu) | 14,9 | 20,1% | 10,8% | — |
| SARIMA | 18,8 | 23,7% | 19,4% | −18,3% |
| Regresi deret waktu | 23,2 | 24,5% | 23,0% | −22,3% |
| ARIMA | 28,8 | 32,8% | 16,4% | −63,6% |

**Bahan diskusi.**

- Regresi punya bentuk mingguan yang benar tetapi tertinggal saat musim ramai (tren lurus dari semua data). ARIMA mengikuti level tetapi tidak tahu pola mingguan. ARIMAX dan SARIMAX menggabungkan keduanya.
- SARIMA tanpa `Libur` kalah dari naive; dengan `Libur`, menjadi model terbaik.
- Keunggulan model terbaik atas naive kecil (±8% relatif). Data transaksi harian berisik karena pesanan grosir.

### 6. Ramalan 5–11 Desember 2011 (SARIMAX dilatih ulang sampai 4 Des)

| Hari | Ramalan | Rentang 80% | Staf* |
|---|---|---|---|
| Senin 5 | 105 | 87 – 122 | 7 |
| Selasa 6 | 119 | 100 – 137 | 7 |
| Rabu 7 | 116 | 97 – 135 | 7 |
| Kamis 8 | 125 | 105 – 144 | 8 |
| Jumat 9 | 107 | 88 – 127 | 7 |
| Sabtu 10 | tutup | — | 0 |
| Minggu 11 | 81 | 61 – 101 | 6 |

Total **652 transaksi**. *Staf = batas atas 80% ÷ 20, dibulatkan ke atas. **Kapasitas 20 pesanan per orang per hari adalah asumsi contoh**, bukan dari data.

### 7. Cek kenyataan (5–8 Desember 2011)

| Hari | Ramalan | Aktual | Meleset (÷ aktual) | Di rentang 80% |
|---|---|---|---|---|
| Senin | 105 | 127 | +17,7% | tidak |
| Selasa | 119 | 115 | −3,1% | ya |
| Rabu | 116 | 106 | −9,5% | ya |
| Kamis | 125 | 120 | −4,0% | ya |

MAPE 8,6% (naive 7,4%). Empat hari terlalu sedikit untuk menilai model; evaluasi 13 minggu lebih bisa dipercaya.

Angka bisa sedikit berbeda jika versi statsmodels berbeda.

### File keluaran (disimpan ke `FOLDER`)

| File | Isi |
|---|---|
| `transaksi_harian.csv` | Dataframe harian (374 baris), kamus data di atas |
| `ramalan_transaksi_minggu_depan.csv` | `Tanggal`, `Hari`, `ramalan`, `bawah_80`, `atas_80`, `staf_disarankan` |
| `perbandingan_model_ts.csv` | MAE, MAPE, meleset mingguan, dan perbaikan vs naive untuk 6 model |

---

## Tentang materi pertemuan ini

**Business case.** Awal September 2011. Musim ramai menjelang Natal mulai terasa. Kepala gudang: *"Setiap Senin pagi saya menyusun jadwal tim pengepakan untuk seminggu. Berapa transaksi yang harus kami proses setiap hari minggu ini? Kalau kurang orang, paket terlambat; kalau kelebihan orang, biaya terbuang. Bisakah kalian kirim perkiraannya setiap Senin, beserta batas amannya?"*

| Pertanyaan bisnis | Pertanyaan data / teknik |
|---|---|
| Bagaimana mengubah data transaksi menjadi data per hari? | Agregasi harian, melengkapi kalender |
| Seperti apa pola transaksi dari hari ke hari? | Plot deret waktu, pola mingguan, tren, hari libur |
| Seberapa baik tebakan paling sederhana? | Naive: sama dengan minggu lalu |
| Faktor apa yang menjelaskan jumlah transaksi harian? | Time Series Regression: tren, dummy hari, libur |
| Apakah model regresi sudah cukup? | Residual, ACF, Ljung-Box, Durbin-Watson |
| Bisakah model belajar dari hari-hari sebelumnya? | Stasioneritas, ADF, ACF/PACF, ARIMA, ARIMAX |
| Bagaimana menangkap pola mingguan yang berulang? | SARIMA, SARIMAX |
| Model mana yang dipakai, dan apakah hasilnya bukan kebetulan? | Evaluasi bergulir 13 minggu |
| Berapa transaksi minggu depan, dan berapa batas amannya? | Ramalan 7 hari + rentang 80% |

**Kenapa target jumlah transaksi, bukan omzet.** Beban kerja gudang ditentukan banyaknya pesanan. Omzet harian juga jauh lebih berisik karena pesanan grosir besar (misalnya 9 Des 2011: £200.919 dari 44 transaksi). Omzet dijadikan tugas.

**Kenapa Time Series Regression lebih dulu.** Mahasiswa sudah mengenal regresi dari Pertemuan 5. Residual regresi yang berautokorelasi menjadi alasan konkret untuk pindah ke ARIMA, dan ARIMAX diperkenalkan sebagai "regresi yang galatnya dimodelkan ARIMA".

**Alur notebook.** Muat data transaksi → bersihkan → agregasi harian → lengkapi kalender dan tandai libur → plot, pola mingguan, keterbatasan satu tahun → evaluasi bergulir mingguan → naive → regresi dan membaca koefisien → residual, ACF, Ljung-Box → differencing, ADF, ACF/PACF → ARIMA → ARIMAX → SARIMA → SARIMAX (diagnostik residual) → perbandingan → model final, ramalan 7 hari, jadwal staf → cek dengan kenyataan.

**Tujuan pembelajaran.** Setelah pertemuan ini mahasiswa dapat:

1. Mengubah data transaksi menjadi deret waktu harian: agregasi, melengkapi kalender, menandai hari tutup.
2. Mengenali tren, pola mingguan, dan hari libur pada deret waktu.
3. Menilai ramalan dengan evaluasi bergulir dan menjelaskan kenapa pembagian acak salah.
4. Membuat baseline naive musiman sebagai pembanding wajib.
5. Membangun Time Series Regression dengan dummy hari dan variabel kalender, lalu membaca koefisiennya.
6. Memeriksa autokorelasi residual dengan ACF, Ljung-Box, dan Durbin-Watson.
7. Menjelaskan stasioneritas dan differencing, serta membaca ACF/PACF untuk kandidat order.
8. Membangun ARIMA, ARIMAX, SARIMA, dan SARIMAX dengan `statsmodels` dan memilih order dengan AIC.
9. Menjelaskan syarat variabel *exogenous*: nilainya harus diketahui untuk masa depan.
10. Menyajikan ramalan beserta rentang keyakinan dan menerjemahkannya menjadi keputusan operasional.

**Cara memakai notebook.** Buka `08_Time_Series_Analytics.ipynb` di GitHub, lalu klik lencana **Open in Colab**. Sebelumnya, ganti `[username]` dan `[nama-repo]` pada lencana, dan salin `online_retail_II 2.xlsx - Year 2010-2011.csv` dari folder Meet 1 ke `FOLDER` (atau ubah `FILE_TRANSAKSI`). Seluruh notebook berjalan ±30–60 detik di Colab (paling lama: evaluasi bergulir, 13 kali latih ulang per model).

**Urutan penyampaian.** `08a` (konsep) → `08b` (evaluasi) → `08` (kasus RetailKu) → notebook.

**Perkiraan waktu.** Slide konsep dan evaluasi ±45 menit, slide praktik ±30 menit, notebook 75–90 menit.

**Output mahasiswa.** Notebook yang sudah dijalankan (termasuk tugas 1 dan 2), `transaksi_harian.csv`, `ramalan_transaksi_minggu_depan.csv`, dan memo 5–7 kalimat untuk kepala gudang.

**Catatan untuk dosen.**

- Uji coba dengan kedua sheet Online Retail II (Des 2009 – Des 2011) dan target omzet harian: regresi dengan dummy hari + bulan tetap terbaik (MAPE harian ±27%), dan model ber-differencing gagal mengantisipasi lonjakan Sep–Nov saat meramal 3 bulan sekaligus. Karena itu kasusnya dibuat sebagai ramalan 7 hari yang diperbarui setiap minggu.
- Tugas 1 (omzet harian, evaluasi bergulir yang sama, order dipilih ulang dengan AIC): MAPE harian ARIMAX ±27,5%, SARIMA ±28,3%, regresi ±29,7%, naive ±37,2%. Urutan model mirip, tetapi selisihnya kecil karena omzet sangat berisik.

**Selanjutnya.** Final project dengan `retailku_final_project.csv`: dikumpulkan di Pertemuan 9, presentasi Pertemuan 9 dan 10.

---

## Lisensi dan sitasi

Dataset dilisensikan di bawah [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

> Chen, D. (2012). Online Retail II [Dataset]. UCI Machine Learning Repository. https://doi.org/10.24432/C5CG6D
