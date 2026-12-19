# Perbandingan Metode Pengelompokan Klasik, Robust, dan Probabilistik (K-Means, K-Medoids, dan Gaussian Mixture Model) dengan Evaluasi Bootstrap dan Simulasi Monte Carlo pada Kerentanan Pangan Kabupaten/Kota

Pemrograman Statistika (STA2561)

Program Studi Magister Statistika dan Sains Data, Institut Pertanian Bogor

2026

## 1. Pendahuluan

Dua kelompok wilayah dapat memiliki rata-rata IKP yang berdekatan meskipun menghadapi kendala pangan yang berbeda. Pada hasil K-Medoids dengan skala Median–MAD, rata-rata IKP kelompok agraris dan perkotaan hanya terpaut 0,76 poin. Selisih rata-rata persentase rumah tangga tanpa akses air bersih mencapai 15,44 poin persentase.

Penelitian ini bertujuan mengidentifikasi karakteristik tiap kelompok, membandingkan hasil tiga metode pengelompokan, dan menilai kepekaan keanggotaan terhadap perubahan sampel serta keberadaan pencilan.

## 2. Data dan variabel

Data bersumber dari *Food Security and Vulnerability Atlas* (FSVA) Nasional tahun 2025 yang diterbitkan oleh [Badan Pangan Nasional](https://fsva.badanpangan.go.id/). Unit analisis meliputi 416 kabupaten dan 98 kota di 38 provinsi. Data penelitian dan kamus variabel tersedia dalam [berkas FSVA 2025](Data/FSVA_2025_Data_Clean.xlsx).

### 2.1 Indikator penelitian

| Kode | Indikator | Pilar |
| --- | --- | --- |
| NCPR | Rasio konsumsi normatif terhadap ketersediaan bersih | Ketersediaan |
| ENERGI | Ketersediaan energi | Ketersediaan |
| PROHE | Ketersediaan protein hewani | Ketersediaan |
| CBPK | Cadangan beras pemerintah daerah | Ketersediaan |
| MISKIN | Persentase penduduk miskin | Keterjangkauan |
| CVHARGA | Koefisien variasi harga pangan | Keterjangkauan |
| POU | Prevalensi kurang konsumsi pangan | Keterjangkauan |
| RLSP | Rata-rata lama sekolah perempuan di atas 15 tahun | Pemanfaatan |
| TNPAIR | Rumah tangga tanpa akses air bersih | Pemanfaatan |
| AMANPANGN | Pangan yang memenuhi standar keamanan | Pemanfaatan |
| PPH | Skor Pola Pangan Harapan | Pemanfaatan |
| STUNTING | Prevalensi balita stunting | Pemanfaatan |

### 2.2 Cuplikan data

| Kabupaten/kota | Provinsi | Kemiskinan | PoU | Stunting | IKP |
| --- | --- | ---: | ---: | ---: | ---: |
| Tambrauw | Papua Barat Daya | 29,90% | 21,20% | 31,80% | 44,22 |
| Langkat | Sumatera Utara | 9,00% | 8,80% | 16,90% | 71,06 |
| Kota Batam | Kepulauan Riau | 4,90% | 7,90% | 14,00% | 74,55 |
| Kapuas Hulu | Kalimantan Barat | 7,40% | 15,50% | 16,70% | 68,28 |

[Tabel tingkat wilayah](Data/Tabel/09_ketidakpastian_klaster_514_wilayah.csv) memuat hasil untuk seluruh kabupaten dan kota. IKP dan Prioritas Komposit disimpan untuk membandingkan hasil setelah klaster terbentuk.

## 3. Metode penelitian

Analisis diawali dengan pemeriksaan kode wilayah, nilai hilang, pencilan, dan penumpukan nilai pada batas pengukuran. Standardisasi Z-Score menggunakan rata-rata dan simpangan baku, sedangkan Median–MAD menggunakan median dan simpangan absolut median terskala.

K-Means meminimalkan jumlah kuadrat jarak terhadap pusat klaster. K-Medoids menggunakan algoritma *Partitioning Around Medoids* (PAM) untuk memilih wilayah yang mewakili setiap klaster. GMM mengestimasi peluang keanggotaan melalui algoritma *Expectation-Maximization*.

Jumlah klaster yang dibandingkan berkisar antara dua dan enam. Silhouette digunakan untuk menilai pemisahan klaster dan Bayesian Information Criterion (BIC) untuk membandingkan model GMM. Koefisien determinasi (R²) mengukur proporsi keragaman IKP yang dijelaskan oleh perbedaan rata-rata antarklaster.

Stabilitas dinilai melalui 150 ulangan Bootstrap per kombinasi dan 38 putaran Jackknife provinsi untuk K-Means dengan Z-Score serta PAM dan GMM dengan Median–MAD. Simulasi Monte Carlo mencakup lima tingkat kontaminasi dengan 60 ulangan per tingkat. ARI mengukur kesesuaian dua pengelompokan setelah memperhitungkan kesesuaian acak. Nilai 1 menunjukkan pembagian yang identik.

## 4. Hasil dan pembahasan

### 4.1 Statistik deskriptif

Seluruh 514 kode wilayah unik dan 12 indikator lengkap. Berdasarkan pagar Tukey, terdapat 46 pencilan PoU dan 33 pencilan kemiskinan. Wilayah tersebut tetap dianalisis karena nilai ekstrem dapat mencerminkan kondisi pangan yang perlu ditinjau.

![Sebaran 12 indikator dan pencilan berdasarkan pagar Tukey](Image/fig01_eda_sebaran_pencilan.png)

| Indikator | Rata-rata | Median | Minimum | Maksimum | Pencilan |
| --- | ---: | ---: | ---: | ---: | ---: |
| NCPR | 3,34 | 1,29 | 0,09 | 10,00 | 0 |
| ENERGI | 95,96 | 95,85 | 69,10 | 120,00 | 15 |
| PROHE | 89,30 | 88,90 | 28,00 | 120,00 | 5 |
| CBPK | 38,10 | 20,40 | 0,00 | 100,00 | 0 |
| MISKIN | 11,17 | 9,30 | 2,20 | 41,40 | 33 |
| CVHARGA | 5,79 | 5,55 | 2,00 | 20,00 | 16 |
| POU | 11,08 | 8,70 | 0,90 | 57,90 | 46 |
| RLSP | 8,96 | 8,84 | 1,89 | 12,00 | 14 |
| TNPAIR | 27,55 | 23,95 | 0,00 | 100,00 | 20 |
| AMANPANGN | 55,10 | 59,15 | 0,00 | 99,90 | 0 |
| PPH | 85,15 | 87,50 | 43,00 | 98,40 | 19 |
| STUNTING | 22,95 | 22,30 | 1,60 | 65,00 | 9 |

### 4.2 Korelasi antarindikator

Korelasi Spearman antara skor PPH dan PoU sebesar −0,56. Daerah dengan pola konsumsi yang lebih beragam cenderung memiliki prevalensi kurang konsumsi pangan yang lebih rendah. Hubungan ini tidak menunjukkan sebab akibat.

<p align="center"><img src="Image/fig02_matriks_korelasi_indikator.png" width="680" alt="Korelasi Spearman antarindikator pangan"></p>

### 4.3 Penentuan jumlah klaster

![Skor Silhouette dan BIC untuk dua sampai enam klaster](Image/fig03_seleksi_jumlah_klaster.png)

Pada skala Median–MAD, Silhouette PAM tertinggi diperoleh pada dua klaster (0,3699), sementara BIC GMM tertinggi diperoleh pada empat klaster. Tiga klaster dipilih untuk membedakan profil rentan, agraris, dan perkotaan. Pada tiga klaster, Silhouette PAM masih sebesar 0,3596 saat seleksi.

### 4.4 K-Means

K-Means menggunakan rata-rata indikator sebagai pusat kelompok. Dengan Median–MAD, rata-rata Silhouette meningkat dari 0,182 menjadi 0,363. Kombinasi ini juga mencatat rata-rata *Adjusted Rand Index* (ARI) Bootstrap tertinggi, yaitu 0,964. ARI sebesar 1 berarti dua pembagian identik walaupun nomor klaster berubah.

### 4.5 K-Medoids

K-Medoids atau *Partitioning Around Medoids* (PAM) memilih wilayah nyata sebagai pusat klaster. Pada model akhir, PAM memakai jarak Euclidean untuk Z-Score dan Manhattan untuk Median–MAD. Karena skala dan jarak sama-sama berubah, kenaikan Silhouette tidak dapat dikaitkan seluruhnya dengan standardisasi.

| Profil Median–MAD | Wilayah | Medoid | Rata-rata IKP | Tanpa air bersih |
| --- | ---: | --- | ---: | ---: |
| K1 Rentan tinggi | 50 | Kabupaten Tambrauw | 44,73 | 60,43% |
| K2 Agraris | 373 | Kabupaten Langkat | 72,54 | 27,03% |
| K3 Perkotaan | 91 | Kota Batam | 71,78 | 11,59% |

[Profil kelompok](Data/Tabel/05_profil_indikator_klaster.csv) menggunakan rata-rata nilai asli dengan bobot sama untuk setiap wilayah. [Medoid](Data/Tabel/06_wilayah_medoid_representatif.csv) dipilih berdasarkan kedekatan pada 12 indikator.

### 4.6 Gaussian Mixture Model

GMM dengan skala Median–MAD memperkirakan peluang keanggotaan pada setiap klaster. Di Kabupaten Kapuas Hulu, peluangnya 30,38% untuk K1, 46,85% untuk K2, dan 22,77% untuk K3. Walaupun K2 paling besar, dua alternatif lain masih cukup mungkin.

Entropi ternormalisasi mendekati 1 ketika peluang tersebar merata. Dengan ambang 0,50, sebanyak 19 kabupaten perlu ditinjau lebih lanjut. Kapuas Hulu memiliki entropi tertinggi (0,9595).

### 4.7 Evaluasi dan perbandingan klaster

| Metode | Skala | Silhouette | R² IKP | Rata-rata ARI Bootstrap | Konsensus |
| --- | --- | ---: | ---: | ---: | ---: |
| K-Means | Z-Score | 0,182 | 59,6% | 0,846 | 89,97% |
| K-Means | Median–MAD | 0,363 | 53,8% | 0,964 | 98,83% |
| K-Medoids | Z-Score | 0,090 | 62,7% | 0,402 | 64,53% |
| K-Medoids | Median–MAD | 0,353 | 57,2% | 0,711 | 81,68% |
| GMM | Z-Score | 0,136 | 57,7% | 0,593 | 74,90% |
| GMM | Median–MAD | 0,212 | 57,7% | 0,612 | 76,99% |

K-Means Median–MAD paling konsisten saat sampel diambil ulang. PAM Z-Score paling banyak menjelaskan variasi IKP. Nilai R² tidak menyatakan persentase wilayah yang dikelompokkan dengan benar.

Pada tiga klaster dengan skala Median–MAD, PAM menggunakan jarak Euclidean saat seleksi (Silhouette 0,3596) dan Manhattan pada model akhir (0,3528). Pada skala yang sama, GMM memilih VVE dari kandidat bawaan `mclust` saat seleksi (0,3275) dan VVI dari empat kandidat EEI, VEI, VVI, dan EEE pada pemodelan akhir (0,2118). Seluruh Silhouette dihitung dengan jarak Euclidean. Perbedaan pengaturan ini menjelaskan mengapa skor pada [seleksi K](Data/Tabel/02_seleksi_jumlah_klaster.csv) dapat berbeda dari [hasil akhir](Data/Tabel/14_ringkasan_laporan.csv).

### 4.8 Proyeksi komponen utama (PCA)

![Proyeksi PCA untuk K-Means, K-Medoids dan GMM](Image/fig04_perbandingan_pca_3metode.png)

Setiap titik mewakili satu wilayah. Dua komponen utama memudahkan pembacaan pola pada bidang datar. Model tetap dibentuk menggunakan seluruh 12 indikator.

### 4.9 Profil indikator dan sebaran IKP

![Median Z-Score dan distribusi IKP per kelompok](Image/fig05_profil_klaster_dan_ikp.png)

Grafik kiri menggunakan median Z-Score. Grafik kanan memperlihatkan mengapa IKP saja sulit membedakan K2 dan K3. Profil akses air bersih dan rasio pasokan pangan membantu menjelaskan perbedaannya.

### 4.10 Stabilitas dan ketidakpastian

![Distribusi ARI Bootstrap dan entropi GMM](Image/fig06_evaluasi_uq_bootstrap_entropi.png)

Pada 150 ulangan Bootstrap, Kapuas Hulu kembali ke K2 sebanyak 124 kali dengan PAM Median–MAD. Konsensus 82,67% mengukur konsistensi label saat sampel berubah, sedangkan entropi mengukur sebaran peluang dalam satu model GMM.

Pada [Jackknife provinsi](Data/Tabel/08_sensitivitas_jackknife_provinsi.csv), PAM Median–MAD menghasilkan pembagian identik dalam 29 dari 38 putaran.

### 4.11 Simulasi Monte Carlo

![Ketahanan enam kombinasi model terhadap kontaminasi pencilan](Image/fig07_simulasi_montecarlo_robustness.png)

Pada setiap ulangan, kemiskinan, variasi harga pangan, PoU, persentase rumah tangga tanpa akses air bersih, dan NCPR di wilayah terpilih dinaikkan secara acak sebesar 5 sampai 8 simpangan baku masing-masing indikator. Standardisasi dihitung kembali. ARI dihitung pada wilayah yang tidak diberi gangguan. PAM Median–MAD menghasilkan rata-rata ARI tertinggi pada kontaminasi 2%, 5%, dan 10%. Pada 5%, selisih rata-rata ARI terhadap K-Means Median–MAD hanya 0,005 (0,760 berbanding 0,755). Pada 15%, PAM Z-Score tertinggi dengan ARI 0,390. Pada kondisi itu, seluruh model sudah berada di bawah 0,40.

### 4.12 Sebaran wilayah dan prioritas pangan

![Sebaran klaster menurut gugus kepulauan dan Prioritas Komposit](Image/fig08_sebaran_regional_klaster_2025.png)

Dari 50 anggota K1, sebanyak 32 berada di Tanah Papua, 11 di Kepulauan Maluku, dan 5 di Nusa Tenggara. Seluruh wilayah Prioritas 1 dan 2 masuk K1. Sebanyak 433 wilayah Prioritas 4–6 terbagi antara K2 (347 wilayah) dan K3 (86 wilayah).

## 5. Kesimpulan dan keterbatasan

K-Means dengan skala Median–MAD memberikan hasil paling konsisten pada pengambilan sampel berulang. K-Medoids dengan skala yang sama membantu mengidentifikasi wilayah perwakilan dan menghasilkan rata-rata ARI tertinggi pada kontaminasi 2%, 5%, dan 10%. GMM melengkapi kedua pendekatan tersebut dengan informasi ketidakpastian keanggotaan.

Perbedaan akses air bersih dan ketersediaan pangan antara kelompok agraris dan perkotaan menunjukkan manfaat penelaahan indikator secara terpisah. Hasil penelitian bersifat deskriptif untuk tahun 2025. Penetapan program memerlukan verifikasi kondisi setempat dan pertimbangan Prioritas Komposit resmi.

## Tim penyusun

| Nama | NIM |
| --- | --- |
| [Thariq Irza](https://github.com/tirzaaa) | M0501261075 |
| Angelina | M0501261007 |
| Ratu Ajeng Fadila Husen | M0501261091 |
