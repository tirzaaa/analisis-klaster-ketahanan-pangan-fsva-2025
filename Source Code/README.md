# Menjalankan analisis FSVA 2025

Gunakan R 4.4 atau lebih baru. Buka terminal pada direktori utama repositori, satu tingkat di atas folder ini. Versi R dan paket yang digunakan tersedia dalam [catatan sesi](session_info.txt).

## 1. Jalankan analisis

```sh
Rscript "Source Code/analisis_klaster_fsva.R"
```

Dari konsol R atau RStudio, gunakan perintah berikut.

```r
source("Source Code/analisis_klaster_fsva.R")
```

Skrip membaca lembar `01_Data_Bersih` dari [workbook FSVA](../Data/FSVA_2025_Data_Clean.xlsx). Paket yang belum tersedia dipasang melalui CRAN. Instalasi awal memerlukan internet dan izin tulis pada pustaka R.

Eksekusi akan memperbarui [14 tabel CSV](../Data/Tabel/), delapan grafik analisis dalam [Image](../Image/), dan informasi sesi. Proses simulasi dapat membutuhkan beberapa menit.

| Bagian skrip | Keluaran |
| --- | --- |
| 0–2 | Pemeriksaan data, pencilan dan standardisasi |
| 3–4 | Fungsi S3, seleksi jumlah klaster, perbandingan enam model dan profil wilayah |
| 5 | 150 ulangan Bootstrap per kombinasi, 38 putaran Jackknife dan entropi GMM |
| 6 | 60 simulasi per tingkat kontaminasi serta ringkasan tiga tabel laporan |
| 7–8 | Tabulasi regional, perbandingan prioritas resmi dan visualisasi |

## 2. Buat notebook HTML

Jika Quarto CLI tersedia, jalankan perintah berikut dari direktori utama repositori.

```sh
quarto render "Source Code/analisis_klaster_fsva.qmd" --to html
```

[Notebook](analisis_klaster_fsva.qmd) menghitung ulang enam model dan membaca ringkasan simulasi dari skrip R. Jika ringkasan belum tersedia atau lebih lama daripada skrip atau dataset, notebook akan memanggil skrip utama. Periksa bahwa tabel Monte Carlo memuat lima tingkat kontaminasi dan enam kombinasi model.

[Kembali ke hasil penelitian](../README.md)
