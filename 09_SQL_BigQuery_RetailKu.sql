-- =====================================================================
-- Pertemuan 9 — Database Relasional & SQL (BigQuery)
-- Data: marketing_campaign.csv (Customer Personality Analysis, Kaggle)
-- Dataset BigQuery: retailku   ·   Tabel mentah: retailku.marketing_campaign
--
-- Cara pakai: jalankan per blok (blok kode → tombol Run).
-- Tabel di BigQuery sandbox terhapus otomatis setelah 60 hari.
-- Jika itu terjadi: upload ulang CSV (09b langkah 6–8), lalu jalankan
-- BAGIAN 2 dan BAGIAN 3 file ini dari atas sampai bawah.
-- =====================================================================


-- =====================================================================
-- BAGIAN 1 — SQL pada satu tabel (09c slide 4–13)
-- =====================================================================

-- 1.1 SELECT, alias, ORDER BY, LIMIT
SELECT
  ID,
  Year_Birth AS tahun_lahir,
  Education  AS pendidikan,
  Income
FROM retailku.marketing_campaign
ORDER BY ID
LIMIT 5;

-- 1.2 WHERE: data yang aneh (hasil: 11 baris)
SELECT ID, Year_Birth,
       Marital_Status, Income
FROM retailku.marketing_campaign
WHERE Year_Birth < 1920
   OR Income > 200000
   OR Marital_Status IN
      ('Alone', 'Absurd', 'YOLO')
ORDER BY ID;

-- 1.3 NULL (hasil: 24)
SELECT COUNT(*) AS income_kosong
FROM retailku.marketing_campaign
WHERE Income IS NULL;

-- 1.4 Kolom hitungan dan ORDER BY
SELECT
  ID, Income,
  MntWines + MntFruits
  + MntMeatProducts + MntFishProducts
  + MntSweetProducts + MntGoldProds
    AS total_belanja,
  Response
FROM retailku.marketing_campaign
ORDER BY total_belanja DESC, ID
LIMIT 5;

-- 1.5 Fungsi agregat (hasil: 2240, 2216, 52247.0, 334, 14.9)
SELECT
  COUNT(*)              AS jumlah_pelanggan,
  COUNT(Income)         AS income_terisi,
  ROUND(AVG(Income))    AS rata_income,
  COUNTIF(Response = 1) AS merespons,
  ROUND(AVG(Response) * 100, 1)
                        AS persen_respons
FROM retailku.marketing_campaign;

-- 1.6 GROUP BY
SELECT
  Education,
  COUNT(*) AS pelanggan,
  ROUND(AVG(Income)) AS rata_income,
  ROUND(AVG(Response) * 100, 1)
    AS persen_respons
FROM retailku.marketing_campaign
GROUP BY Education
ORDER BY persen_respons DESC;

-- 1.7 HAVING
SELECT
  Marital_Status,
  COUNT(*) AS pelanggan,
  ROUND(AVG(Response) * 100, 1)
    AS persen_respons
FROM retailku.marketing_campaign
GROUP BY Marital_Status
HAVING COUNT(*) >= 50
ORDER BY persen_respons DESC;

-- 1.8 CASE WHEN: kelompok umur (umur dihitung terhadap 2014)
SELECT
  CASE
    WHEN 2014 - Year_Birth < 35 THEN '1. <35'
    WHEN 2014 - Year_Birth < 50 THEN '2. 35-49'
    WHEN 2014 - Year_Birth < 65 THEN '3. 50-64'
    ELSE '4. 65+'
  END AS kelompok_umur,
  COUNT(*) AS pelanggan,
  ROUND(AVG(Income)) AS rata_income,
  ROUND(AVG(Response) * 100, 1)
    AS persen_respons
FROM retailku.marketing_campaign
WHERE Year_Birth >= 1920
GROUP BY kelompok_umur
ORDER BY kelompok_umur;

-- 1.9 Tanggal: STRING '04-09-2012' → DATE
SELECT
  EXTRACT(YEAR FROM
    PARSE_DATE('%d-%m-%Y', Dt_Customer)
  ) AS tahun_daftar,
  COUNT(*) AS pelanggan
FROM retailku.marketing_campaign
GROUP BY tahun_daftar
ORDER BY tahun_daftar;

-- 1.10 Data kembar jika ID diabaikan (hasil: 2058)
SELECT COUNT(*) AS baris_unik
FROM (
  SELECT DISTINCT * EXCEPT (ID)
  FROM retailku.marketing_campaign
);


-- =====================================================================
-- BAGIAN 2 — Membangun database relasional (09c slide 15–21)
-- Sandbox tidak mendukung INSERT/UPDATE/DELETE → CREATE TABLE … AS SELECT
-- =====================================================================

-- 2.1 pelanggan (2.240 baris, 15 kolom)
-- Jika Dt_Customer sudah terbaca DATE saat upload, ganti PARSE_DATE(...)
-- dengan:  Dt_Customer AS Tgl_Daftar
CREATE OR REPLACE TABLE retailku.pelanggan AS
SELECT
  ID, Year_Birth, Education, Marital_Status,
  Income, Kidhome, Teenhome,
  PARSE_DATE('%d-%m-%Y', Dt_Customer)
    AS Tgl_Daftar,
  Recency,
  NumDealsPurchases, NumWebPurchases,
  NumCatalogPurchases, NumStorePurchases,
  NumWebVisitsMonth, Complain
FROM retailku.marketing_campaign;

-- 2.2 kategori_produk (6 baris)
CREATE OR REPLACE TABLE
  retailku.kategori_produk AS
SELECT *
FROM UNNEST(ARRAY<STRUCT<
  kode_kategori STRING,
  nama_kategori STRING>>[
  ('WINE',  'Anggur'),
  ('FRUIT', 'Buah'),
  ('MEAT',  'Daging'),
  ('FISH',  'Ikan'),
  ('SWEET', 'Makanan manis'),
  ('GOLD',  'Produk emas')
]);

-- 2.3 kampanye (6 baris)
CREATE OR REPLACE TABLE
  retailku.kampanye AS
SELECT *
FROM UNNEST(ARRAY<STRUCT<
  kampanye_ke INT64,
  nama_kampanye STRING>>[
  (1, 'Kampanye 1'),
  (2, 'Kampanye 2'),
  (3, 'Kampanye 3'),
  (4, 'Kampanye 4'),
  (5, 'Kampanye 5'),
  (6, 'Kampanye terakhir')
]);

-- 2.4 belanja (13.440 baris)
CREATE OR REPLACE TABLE retailku.belanja AS
SELECT ID, kode_kategori, jumlah
FROM retailku.marketing_campaign
UNPIVOT (
  jumlah FOR kode_kategori IN (
    MntWines         AS 'WINE',
    MntFruits        AS 'FRUIT',
    MntMeatProducts  AS 'MEAT',
    MntFishProducts  AS 'FISH',
    MntSweetProducts AS 'SWEET',
    MntGoldProds     AS 'GOLD'
  )
);

-- 2.5 respons_kampanye (13.440 baris); Response = kampanye ke-6 (terakhir)
CREATE OR REPLACE TABLE
  retailku.respons_kampanye AS
SELECT ID, kampanye_ke, diterima
FROM retailku.marketing_campaign
UNPIVOT (
  diterima FOR kampanye_ke IN (
    AcceptedCmp1 AS 1, AcceptedCmp2 AS 2,
    AcceptedCmp3 AS 3, AcceptedCmp4 AS 4,
    AcceptedCmp5 AS 5, Response     AS 6
  )
);

-- 2.6 Primary key (NOT ENFORCED wajib di BigQuery)
-- CREATE OR REPLACE TABLE membuat ulang tabel tanpa key: jalankan ulang blok ini setelahnya.
ALTER TABLE retailku.pelanggan
  ADD PRIMARY KEY (ID) NOT ENFORCED;
ALTER TABLE retailku.kategori_produk
  ADD PRIMARY KEY (kode_kategori) NOT ENFORCED;
ALTER TABLE retailku.kampanye
  ADD PRIMARY KEY (kampanye_ke) NOT ENFORCED;
ALTER TABLE retailku.belanja
  ADD PRIMARY KEY (ID, kode_kategori) NOT ENFORCED;
ALTER TABLE retailku.respons_kampanye
  ADD PRIMARY KEY (ID, kampanye_ke) NOT ENFORCED;

-- 2.7 Foreign key
ALTER TABLE retailku.belanja
  ADD CONSTRAINT fk_belanja_pelanggan
  FOREIGN KEY (ID)
  REFERENCES retailku.pelanggan(ID) NOT ENFORCED;
ALTER TABLE retailku.belanja
  ADD CONSTRAINT fk_belanja_kategori
  FOREIGN KEY (kode_kategori)
  REFERENCES retailku.kategori_produk(kode_kategori) NOT ENFORCED;
ALTER TABLE retailku.respons_kampanye
  ADD CONSTRAINT fk_respons_pelanggan
  FOREIGN KEY (ID)
  REFERENCES retailku.pelanggan(ID) NOT ENFORCED;
ALTER TABLE retailku.respons_kampanye
  ADD CONSTRAINT fk_respons_kampanye
  FOREIGN KEY (kampanye_ke)
  REFERENCES retailku.kampanye(kampanye_ke) NOT ENFORCED;

-- 2.8 Cek integritas
-- (a) PK unik? Hasil yang benar: "There is no data to display"
SELECT ID, COUNT(*) AS n
FROM retailku.pelanggan
GROUP BY ID
HAVING COUNT(*) > 1;

-- (b) Baris yatim? Semua hasil harus 0
SELECT COUNT(*) AS baris_yatim
FROM retailku.respons_kampanye AS r
LEFT JOIN retailku.pelanggan AS p
  ON r.ID = p.ID
WHERE p.ID IS NULL;

SELECT COUNT(*) AS baris_yatim
FROM retailku.respons_kampanye AS r
LEFT JOIN retailku.kampanye AS k
  ON r.kampanye_ke = k.kampanye_ke
WHERE k.kampanye_ke IS NULL;

SELECT COUNT(*) AS baris_yatim
FROM retailku.belanja AS b
LEFT JOIN retailku.pelanggan AS p
  ON b.ID = p.ID
WHERE p.ID IS NULL;

SELECT COUNT(*) AS baris_yatim
FROM retailku.belanja AS b
LEFT JOIN retailku.kategori_produk AS kp
  ON b.kode_kategori = kp.kode_kategori
WHERE kp.kode_kategori IS NULL;


-- =====================================================================
-- BAGIAN 3 — JOIN, WITH, VIEW (09c slide 23–28)
-- =====================================================================

-- 3.1 Kampanye mana yang paling berhasil?
SELECT
  k.kampanye_ke,
  k.nama_kampanye,
  SUM(r.diterima) AS menerima,
  ROUND(AVG(r.diterima) * 100, 1)
    AS persen_menerima
FROM retailku.respons_kampanye AS r
JOIN retailku.kampanye AS k
  ON r.kampanye_ke = k.kampanye_ke
GROUP BY k.kampanye_ke, k.nama_kampanye
ORDER BY k.kampanye_ke;

-- 3.2 Kategori produk penyumbang belanja terbesar
SELECT
  kp.nama_kategori,
  SUM(b.jumlah) AS total_belanja,
  ROUND(100 * SUM(b.jumlah) /
    (SELECT SUM(jumlah)
     FROM retailku.belanja), 1)
    AS persen
FROM retailku.belanja AS b
JOIN retailku.kategori_produk AS kp
  ON b.kode_kategori = kp.kode_kategori
GROUP BY kp.nama_kategori
ORDER BY total_belanja DESC;

-- 3.3 WITH: respons kampanye terakhir menurut riwayat kampanye 1–5
WITH riwayat AS (
  SELECT
    ID,
    SUM(IF(kampanye_ke <= 5, diterima, 0))
      AS diterima_sebelumnya,
    MAX(IF(kampanye_ke = 6, diterima, 0))
      AS respons_terakhir
  FROM retailku.respons_kampanye
  GROUP BY ID
)
SELECT
  CASE
    WHEN diterima_sebelumnya = 0 THEN '0 kali'
    WHEN diterima_sebelumnya = 1 THEN '1 kali'
    ELSE '2 kali atau lebih'
  END AS kali_menerima,
  COUNT(*) AS pelanggan,
  ROUND(AVG(respons_terakhir) * 100, 1)
    AS persen_respons_terakhir
FROM riwayat
GROUP BY kali_menerima
ORDER BY kali_menerima;

-- 3.4 LEFT JOIN: belanja ≥ 1.000 tetapi belum pernah menerima kampanye (289 baris)
WITH pernah_menerima AS (
  SELECT DISTINCT ID
  FROM retailku.respons_kampanye
  WHERE diterima = 1
),
total AS (
  SELECT ID, SUM(jumlah) AS total_belanja
  FROM retailku.belanja
  GROUP BY ID
)
SELECT p.ID, p.Income, t.total_belanja
FROM retailku.pelanggan AS p
JOIN total AS t ON p.ID = t.ID
LEFT JOIN pernah_menerima AS m
  ON p.ID = m.ID
WHERE m.ID IS NULL
  AND t.total_belanja >= 1000
ORDER BY t.total_belanja DESC, p.ID;

-- 3.5 VIEW untuk Data Studio (Pertemuan 10)
CREATE OR REPLACE VIEW
  retailku.v_pelanggan_dashboard AS
WITH total AS (
  SELECT ID, SUM(jumlah) AS TotalSpend
  FROM retailku.belanja GROUP BY ID
),
kamp AS (
  SELECT ID,
    SUM(IF(kampanye_ke <= 5, diterima, 0))
      AS kampanye_diterima,
    MAX(IF(kampanye_ke = 6, diterima, 0))
      AS Response
  FROM retailku.respons_kampanye GROUP BY ID
)
SELECT
  p.ID, p.Education, p.Marital_Status,
  p.Income, 2014 - p.Year_Birth AS Umur,
  p.Kidhome + p.Teenhome AS Children,
  p.Tgl_Daftar, t.TotalSpend,
  k.kampanye_diterima, k.Response
FROM retailku.pelanggan AS p
JOIN total AS t ON p.ID = t.ID
JOIN kamp AS k ON p.ID = k.ID;

-- 3.6 Cek view (hasil: 2240, 1356988, 334)
SELECT COUNT(*) AS baris,
       SUM(TotalSpend) AS total_belanja,
       SUM(Response) AS merespons
FROM retailku.v_pelanggan_dashboard;


-- =====================================================================
-- TUGAS (tulis jawabanmu di bawah setiap nomor)
-- =====================================================================
-- 1. Buat tabel kanal (WEB, CATALOG, STORE) dengan UNNEST dan
--    pembelian_kanal dengan UNPIVOT dari NumWebPurchases,
--    NumCatalogPurchases, NumStorePurchases. Tambahkan PK/FK, cek baris yatim.
-- 2. Total pembelian per kanal, dan rata-rata pembelian per kanal untuk
--    responden vs non-responden kampanye terakhir
--    (JOIN ke respons_kampanye dengan kampanye_ke = 6).
-- 3. Persen respons kampanye terakhir per Education dari
--    pelanggan JOIN respons_kampanye. Hasil harus sama dengan query 1.6.
-- 4. Tantangan: buat view v_pelanggan_bersih tanpa data kembar dan tanpa
--    11 data aneh dari query 1.2. Berapa barisnya?
