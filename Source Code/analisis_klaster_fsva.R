# ==============================================================================
# MINI PROJECT STA2561 - PEMROGRAMAN STATISTIKA
# Perbandingan Metode Pengelompokan Klasik, Robust, dan Probabilistik (K-Means, K-Medoids, dan Gaussian Mixture Model) dengan Evaluasi Bootstrap dan Simulasi Monte Carlo pada Kerentanan Pangan Kabupaten/Kota
# Tim penyusun: Thariq Irza (M0501261075), Angelina (M0501261007), Ratu Ajeng Fadila Husen (M0501261091)
# Data: FSVA Nasional 2025, Badan Pangan Nasional
# ==============================================================================


# ==============================================================================
# SECTION 0: PERSIAPAN LINGKUNGAN, PACKAGE, DAN PENGATURAN SEED
# Materi STA2561: Pengantar Algoritma & Pemrograman; Pembangkitan Bilangan Acak
# ------------------------------------------------------------------------------
# Pada bagian ini kita memuat seluruh package R yang dibutuhkan, menyiapkan
# folder penyimpanan output (tabel & grafik), serta mengunci nilai awal
# pembangkit bilangan acak (set.seed) untuk memudahkan pengulangan analisis.
# Versi R dan paket dicatat dalam session_info.txt.
# ==============================================================================

paket_wajib <- c(
  "readxl",     # Membaca file Excel FSVA (.xlsx)
  "dplyr",      # Data wrangling / manipulasi tabel secara deklaratif
  "tidyr",      # Transformasi format tabel lebar (wide) <-> panjang (long)
  "ggplot2",    # Visualisasi data berkualitas publikasi
  "patchwork",  # Menggabungkan beberapa grafik ggplot2 menjadi satu panel
  "corrplot",   # Visualisasi matriks korelasi antar-indikator
  "cluster",    # Algoritma K-Medoids / PAM (Partitioning Around Medoids) & Silhouette
  "mclust",     # Gaussian Mixture Model (GMM) via Algoritma EM & Adjusted Rand Index
  "flexclust",  # Evaluasi kemiripan dan konsistensi partisi klaster
  "boot",       # Kerangka kerja resampling nonparametrik
  "scales"      # Pemformatan angka dan persentase pada grafik
)

# Memeriksa dan memasang package apabila belum tersedia di komputer pengguna
paket_kurang <- setdiff(paket_wajib, rownames(installed.packages()))
if (length(paket_kurang) > 0) {
  install.packages(paket_kurang, repos = "https://cloud.r-project.org")
}

# Memuat seluruh package secara bersih tanpa pesan startup yang berlebihan
suppressPackageStartupMessages({
  library(readxl)
  library(cluster)
  library(mclust)
  library(flexclust)
  library(boot)
  library(corrplot)
  library(scales)
  library(ggplot2)
  library(patchwork)
  library(tidyr)
  library(dplyr)
})

# Mengunci seed bilangan acak utama proyek STA2561
set.seed(2561)

# Cari akar repositori dari skrip, direktori kerja, atau lokasi notebook.
cari_proyek <- function() {
  arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  sumber <- unlist(lapply(sys.frames(), function(x) x$ofile))
  lokasi <- c(sumber, gsub("~+~", " ", sub("^--file=", "", arg), fixed = TRUE))
  if ("knitr" %in% loadedNamespaces() && isTRUE(getOption("knitr.in.progress"))) {
    lokasi <- c(knitr::current_input(dir = TRUE), lokasi)
  }
  awal <- unique(c(dirname(normalizePath(lokasi[file.exists(lokasi)], mustWork = FALSE)), getwd()))
  for (folder in awal) {
    repeat {
      if (file.exists(file.path(folder, "Source Code", "analisis_klaster_fsva.R")) &&
          dir.exists(file.path(folder, "Data"))) return(folder)
      induk <- dirname(folder)
      if (identical(induk, folder)) break
      folder <- induk
    }
  }
  stop("Akar proyek tidak ditemukan. Jalankan dari folder repositori.")
}
dir_proyek <- cari_proyek()
dir_data_fsva <- file.path(dir_proyek, "Data")
if (!file.exists(file.path(dir_data_fsva, "FSVA_2025_Data_Clean.xlsx"))) {
  stop("Berkas Data/FSVA_2025_Data_Clean.xlsx belum tersedia. Lihat README.md.")
}

dir_tabel  <- file.path(dir_proyek, "Data", "Tabel")
dir_grafik <- file.path(dir_proyek, "Image")
dir.create(dir_tabel,  recursive = TRUE, showWarnings = FALSE)
dir.create(dir_grafik, recursive = TRUE, showWarnings = FALSE)

cat(">>> [SECTION 0] Lingkungan R dan direktori output siap digunakan.\n")


# ==============================================================================
# SECTION 1: DATA WRANGLING DAN AUDIT KUALITAS DATA (FSVA NASIONAL 2025)
# Materi STA2561: Teknik Munging / Data Wrangling
# ------------------------------------------------------------------------------
# Pada bagian ini kita membaca sumber data utama FSVA Nasional Tahun 2025
# (514 kabupaten/kota di 38 provinsi, terdiri atas 416 kabupaten dan 98 kota),
# yang memuat 12 indikator ketahanan pangan serta skor Indeks Ketahanan Pangan
# (IKP) dan Prioritas Komposit resmi Badan Pangan Nasional (1 s.d. 6) sebagai
# pembanding eksternal. Selanjutnya dilakukan pengelompokan gugus kepulauan
# serta pemeriksaan nilai hilang (missing value), pencilan, dan nilai batas.
# ==============================================================================

path_fsva25 <- file.path(dir_data_fsva, "FSVA_2025_Data_Clean.xlsx")

# Daftar 12 fitur ketahanan pangan resmi pembentuk profil kerentanan
fitur_pangan <- c(
  "ncpr",      # Ketersediaan : Rasio konsumsi normatif thd ketersediaan (-)
  "energi",    # Ketersediaan : Rasio ketersediaan energi per kapita (+)
  "prohe",     # Ketersediaan : Rasio ketersediaan protein hewani (+)
  "cbpk",      # Ketersediaan : Rasio cadangan beras pemerintah kab/kota (+)
  "miskin",    # Akses        : Persentase penduduk miskin (-)
  "cvharga",   # Akses        : Koefisien variasi harga pangan (-)
  "pou",       # Akses        : Prevalence of Undernourishment / kurang gizi (-)
  "rlsp",      # Pemanfaatan  : Rata-rata lama sekolah perempuan >15 thn (+)
  "tnpair",    # Pemanfaatan  : % Rumah tangga tanpa akses air bersih (-)
  "amanpangn", # Pemanfaatan  : % Pangan memenuhi standar keamanan (+)
  "pph",       # Pemanfaatan  : Skor Pola Pangan Harapan (+)
  "stunting"   # Pemanfaatan  : Prevalensi balita stunting (-)
)

label_indikator <- c(
  ncpr      = "NCPR (Rasio Konsumsi/Ketersediaan)",
  energi    = "Ketersediaan Energi",
  prohe     = "Ketersediaan Protein Hewani",
  cbpk      = "Cadangan Beras Pemda (CBPK)",
  miskin    = "Kemiskinan (%)",
  cvharga   = "Volatilitas Harga Pangan (CV)",
  pou       = "Kurang Konsumsi Pangan / PoU (%)",
  rlsp      = "Lama Sekolah Perempuan (Tahun)",
  tnpair    = "Tanpa Air Bersih (%)",
  amanpangn = "Keamanan Pangan (%)",
  pph       = "Skor Pola Pangan Harapan (PPH)",
  stunting  = "Prevalensi Stunting (%)"
)

# 1.1 Membaca FSVA 2025 (Sheet 01_Data_Bersih) & memetakan 7 gugus kepulauan
fsva_2025 <- read_excel(path_fsva25, sheet = "01_Data_Bersih") |>
  as.data.frame() |>
  mutate(
    kode_wilayah = as.character(kode_wilayah),
    gugus_pulau  = case_when(
      provinsi %in% c("Aceh", "Sumatera Utara", "Sumatera Barat", "Riau", "Jambi",
                      "Sumatera Selatan", "Bengkulu", "Lampung",
                      "Kepulauan Bangka Belitung", "Kepulauan Riau") ~ "Sumatera",
      provinsi %in% c("DKI Jakarta", "Jawa Barat", "Jawa Tengah",
                      "Daerah Istimewa Yogyakarta", "Jawa Timur",
                      "Banten", "Bali") ~ "Jawa-Bali",
      provinsi %in% c("Nusa Tenggara Barat", "Nusa Tenggara Timur") ~ "Nusa Tenggara",
      grepl("^Kalimantan", provinsi) ~ "Kalimantan",
      provinsi %in% c("Sulawesi Utara", "Sulawesi Tengah", "Sulawesi Selatan",
                      "Sulawesi Tenggara", "Gorontalo", "Sulawesi Barat") ~ "Sulawesi",
      provinsi %in% c("Maluku", "Maluku Utara") ~ "Kepulauan Maluku",
      grepl("^Papua", provinsi) ~ "Tanah Papua",
      TRUE ~ "Lainnya"
    ),
    gugus_pulau = factor(
      gugus_pulau,
      levels = c("Sumatera", "Jawa-Bali", "Kalimantan", "Sulawesi",
                 "Nusa Tenggara", "Kepulauan Maluku", "Tanah Papua")
    )
  )

# 1.2 Pemeriksaan kualitas dan integritas data (Assertions)
stopifnot(
  nrow(fsva_2025) == 514,
  length(unique(fsva_2025$kode_wilayah)) == 514,
  length(unique(fsva_2025$provinsi)) == 38,
  sum(is.na(fsva_2025[, fitur_pangan])) == 0,
  sum(is.na(fsva_2025$gugus_pulau)) == 0,
  length(unique(fsva_2025$gugus_pulau)) == 7,
  sum(fsva_2025$jenis_wilayah == "Kabupaten") == 416,
  sum(fsva_2025$jenis_wilayah == "Kota") == 98
)

cat(">>> [SECTION 1] Audit Data FSVA 2025 Berhasil: 514 Kab/Kota (38 Provinsi), 0 Missing Value.\n")


# ==============================================================================
# SECTION 2: EXPLORATORY DATA ANALYSIS (EDA) & STANDARDISASI KLASIK VS ROBUST
# Materi STA2561: Pengembangan Fungsi, Wrangling, & Visualisasi Eksploratif
# ------------------------------------------------------------------------------
# Ke-12 indikator FSVA memiliki satuan yang sangat berbeda (rasio 0-10, persen
# 0-100, hingga tahun sekolah 1-12) serta memiliki banyak pencilan (outliers)
# dan penumpukan nilai di batas minimum/maksimum (misalnya CBPK bernilai 0 atau
# 100). Oleh sebab itu kita membandingkan dua fungsi standardisasi:
# 1) Klasik (Z-Score)   : (x - Mean) / SD      -> mudah tertarik oleh pencilan
# 2) Robust (Median-MAD): (x - Median) / MAD   -> tahan terhadap nilai ekstrem
# ==============================================================================

# 2.1 Fungsi penghitung jumlah pencilan berdasarkan aturan pagar Tukey (1.5 * IQR)
hitung_pencilan_iqr <- function(v) {
  q <- quantile(v, probs = c(0.25, 0.75), na.rm = TRUE)
  iqr_val <- q[2] - q[1]
  sum(v < (q[1] - 1.5 * iqr_val) | v > (q[2] + 1.5 * iqr_val))
}

# 2.2 Menyusun tabel statistik deskriptif & diagnostik pencilan 12 indikator FSVA 2025
tabel_eda <- lapply(fitur_pangan, function(kol) {
  v25 <- fsva_2025[[kol]]
  data.frame(
    indikator         = kol,
    nama_indikator    = unname(label_indikator[kol]),
    mean              = round(mean(v25), 2),
    sd                = round(sd(v25), 2),
    median            = round(median(v25), 2),
    mad               = round(mad(v25), 2),
    min               = round(min(v25), 2),
    max               = round(max(v25), 2),
    n_batas_min       = sum(v25 == min(v25)),
    n_batas_maks      = sum(v25 == max(v25)),
    n_pencilan_iqr    = hitung_pencilan_iqr(v25)
  )
}) |> bind_rows()

write.csv(tabel_eda, file.path(dir_tabel, "01_ringkasan_eda_indikator.csv"), row.names = FALSE)

# 2.3 Pengembangan Fungsi Standardisasi Fleksibel (Z-Score vs Median-MAD)
# Fungsi ini menyimpan parameter pusat (center) dan sebaran (scale) sebagai
# atribut objek matriks hasil standardisasi.
standardisasi_pangan <- function(X, metode = c("zscore", "robust")) {
  metode <- match.arg(metode)
  X_mat  <- as.matrix(X)

  if (metode == "zscore") {
    pusat <- colMeans(X_mat)
    skala <- apply(X_mat, 2, sd)
  } else {
    pusat <- apply(X_mat, 2, median)
    skala <- apply(X_mat, 2, mad)
    # Pengaman numerik apabila terdapat variabel dengan MAD = 0
    skala[skala == 0] <- apply(X_mat[, skala == 0, drop = FALSE], 2, IQR) / 1.349
  }

  Z <- sweep(X_mat, 2, pusat, FUN = "-")
  Z <- sweep(Z, 2, skala, FUN = "/")
  attr(Z, "pusat")  <- pusat
  attr(Z, "skala")  <- skala
  attr(Z, "metode") <- metode
  return(Z)
}

X25_raw <- fsva_2025[, fitur_pangan]
Z25_klasik <- standardisasi_pangan(X25_raw, metode = "zscore")
Z25_robust <- standardisasi_pangan(X25_raw, metode = "robust")

cat(">>> [SECTION 2] EDA & Standardisasi (Z-Score vs Median-MAD) selesai.\n")


# ==============================================================================
# SECTION 3: PENGEMBANGAN FUNGSI PENYELARAS LABEL & KELAS OOP S3
# Materi STA2561: Pengembangan Fungsi & Object Oriented Programming (S3)
# ------------------------------------------------------------------------------
# Algoritma clustering tidak mengenal urutan tingkat kerentanan (label Klaster 1
# pada K-Means bisa saja tertukar dengan Klaster 3 pada GMM atau PAM).
# Agar perbandingan antar-metode mudah dibaca, kita membuat fungsi penyelaras
# nomor klaster berdasarkan rata-rata skor kerentanan (Klaster 1 = Paling Rentan
# s.d. Klaster K = Paling Tahan Pangan), lalu membungkus hasil model ke dalam
# kelas OOP S3 'evaluasi_klaster' lengkap dengan method print, summary, & plot.
# ==============================================================================

# 3.1 Fungsi menyelaraskan urutan nomor klaster dari Paling Rentan (1) ke Paling Tahan (K)
# Skor kerentanan komposit sederhana dihitung dari selisih indikator kerentanan
# (miskin, pou, stunting, tnpair, ncpr, cvharga) dikurangi indikator ketahanan.
urutkan_label_kerentanan <- function(label_awal, data_asli, matriks_peluang = NULL) {
  arah_rentan <- c(
    ncpr = 1, energi = -1, prohe = -1, cbpk = -1,
    miskin = 1, cvharga = 1, pou = 1,
    rlsp = -1, tnpair = 1, amanpangn = -1, pph = -1, stunting = 1
  )
  skor_rentan <- as.numeric(scale(data_asli[, names(arah_rentan)]) %*% arah_rentan)
  rata_skor   <- tapply(skor_rentan, label_awal, mean)
  # Mengurutkan dari rata-rata skor kerentanan tertinggi (Klaster 1) ke terendah
  urutan_lama <- as.integer(names(sort(rata_skor, decreasing = TRUE)))
  peta_label  <- match(label_awal, urutan_lama)

  hasil <- list(cluster = peta_label, urutan_asal = urutan_lama)
  if (!is.null(matriks_peluang)) {
    p_urut <- matriks_peluang[, urutan_lama, drop = FALSE]
    colnames(p_urut) <- paste0("Klaster_", seq_len(ncol(p_urut)))
    hasil$prob <- p_urut
  }
  return(hasil)
}

# 3.2 Fungsi Normalized Shannon Entropy untuk mengukur ketidakpastian peluang (0 s.d. 1)
# Nilai mendekati 0 menunjukkan peluang terkonsentrasi pada satu klaster.
# Nilai mendekati 1 menunjukkan peluang hampir merata. Ambang kajian adalah 0,50.
hitung_entropi_norm <- function(matriks_p) {
  K <- ncol(matriks_p)
  p_aman <- pmax(matriks_p, 1e-15)
  -rowSums(p_aman * log(p_aman)) / log(K)
}

# 3.3 Konstruktor Kelas OOP S3 'evaluasi_klaster'
buat_evaluasi_klaster <- function(nama_metode, skema_skala, data_skala, data_asli,
                                  label_klaster, matriks_peluang = NULL, model_asli = NULL) {
  terurut <- urutkan_label_kerentanan(label_klaster, data_asli, matriks_peluang)
  cl      <- terurut$cluster
  K       <- length(unique(cl))

  # Menghitung Silhouette rata-rata menggunakan package 'cluster'
  jarak_euclid <- dist(data_skala, method = "euclidean")
  sil_obj      <- cluster::silhouette(cl, jarak_euclid)
  rata_sil     <- mean(sil_obj[, "sil_width"])

  # Menghitung profil rata-rata IKP resmi Bapanas per klaster (sebagai pembanding eksternal)
  profil_ikp <- tapply(data_asli$ikp, cl, mean)

  # Menghitung metrik ketidakpastian berbasis peluang jika model bersifat probabilistik (GMM)
  if (!is.null(terurut$prob)) {
    peluang_maks   <- apply(terurut$prob, 1, max)
    ketidakpastian <- 1 - peluang_maks
    entropi        <- hitung_entropi_norm(terurut$prob)
  } else {
    peluang_maks   <- rep(NA_real_, nrow(data_asli))
    ketidakpastian <- rep(NA_real_, nrow(data_asli))
    entropi        <- rep(NA_real_, nrow(data_asli))
  }

  obj <- list(
    nama_metode    = nama_metode,
    skema_skala    = skema_skala,
    K              = K,
    cluster        = cl,
    ukuran_klaster = as.integer(table(cl)),
    rata_silhouette = rata_sil,
    silhouette_val = sil_obj[, "sil_width"],
    rata_ikp       = as.numeric(profil_ikp),
    prob           = terurut$prob,
    ketidakpastian = ketidakpastian,
    entropi        = entropi,
    data_skala     = data_skala,
    model_asli     = model_asli
  )
  class(obj) <- "evaluasi_klaster"
  return(obj)
}

# 3.4 Generic Methods OOP S3: print(), summary(), dan plot()
print.evaluasi_klaster <- function(x, ...) {
  cat(sprintf(
    "[Objek evaluasi_klaster] Metode: %s | Skala: %s | K = %d | Rata-rata Silhouette = %.3f\n",
    x$nama_metode, x$skema_skala, x$K, x$rata_silhouette
  ))
  cat("Ukuran anggota per klaster (1=Paling Rentan -> K=Paling Tahan):",
      paste(paste0("K", seq_len(x$K), "=", x$ukuran_klaster), collapse = ", "), "\n")
  invisible(x)
}

summary.evaluasi_klaster <- function(object, ...) {
  df_ringkas <- data.frame(
    Klaster        = paste0("Klaster ", seq_len(object$K)),
    Jumlah_Wilayah = object$ukuran_klaster,
    Persentase     = round(100 * object$ukuran_klaster / sum(object$ukuran_klaster), 1),
    Rata_Rata_IKP  = round(object$rata_ikp, 2)
  )
  cat("=== Ringkasan Evaluasi Klaster Ketahanan Pangan ===\n")
  print(object)
  print(df_ringkas, row.names = FALSE)
  invisible(df_ringkas)
}

plot.evaluasi_klaster <- function(x, judul = NULL, ...) {
  pca <- prcomp(x$data_skala, center = FALSE, scale. = FALSE)
  var_exp <- round(100 * (pca$sdev^2) / sum(pca$sdev^2), 1)
  label_nama <- c("1: Rentan Tinggi", "2: Agraris Tahan-Menengah", "3: Perkotaan Tahan Akses & Gizi")
  if (x$K != 3) label_nama <- paste("Klaster", seq_len(x$K))

  df_plot <- data.frame(
    PC1     = pca$x[, 1],
    PC2     = pca$x[, 2],
    Klaster = factor(x$cluster, levels = seq_len(x$K), labels = label_nama)
  )
  if (is.null(judul)) {
    judul <- paste0(x$nama_metode, " (", x$skema_skala, ") - Silhouette: ",
                    sprintf("%.3f", x$rata_silhouette))
  }
  ggplot(df_plot, aes(x = PC1, y = PC2, color = Klaster, shape = Klaster)) +
    geom_point(alpha = 0.75, size = 2.0) +
    stat_ellipse(level = 0.80, linewidth = 0.7, show.legend = FALSE) +
    scale_color_manual(values = c("#D55E00", "#E69F00", "#0072B2", "#009E73")[seq_len(x$K)]) +
    labs(
      title = judul,
      x = paste0("Komponen Utama 1 (", var_exp[1], "%)"),
      y = paste0("Komponen Utama 2 (", var_exp[2], "%)")
    ) +
    theme_minimal(base_size = 11) +
    theme(legend.position = "bottom", plot.title = element_text(face = "bold", size = 11))
}

cat(">>> [SECTION 3] Fungsi penyelaras klaster dan sistem OOP S3 berhasil dibuat.\n")


# ==============================================================================
# SECTION 4: PEMILIHAN JUMLAH KLASTER (K) & PERBANDINGAN 3 METODE CLUSTERING
# Materi STA2561: Algoritma Pemrograman, Optimasi, & Expectation-Maximization (EM)
# ------------------------------------------------------------------------------
# Kita membandingkan tiga paradigma pengelompokan menggunakan package R:
# 1) K-Means (stats::kmeans)       : Klasik berbasis rata-rata kuadrat jarak
# 2) K-Medoids / PAM (cluster::pam): Robust berbasis titik wilayah aktual (medoid)
# 3) GMM via EM (mclust::Mclust)   : Probabilistik berbasis peluang campuran Gaussian
# Ketiganya dijalankan baik pada data Z-Score (Klasik) maupun Median-MAD (Robust).
# ==============================================================================

# 4.1 Evaluasi Jumlah Klaster K = 2 s.d. 6 pada kedua skema standardisasi
kandidat_K <- 2:6
tabel_seleksi_K <- lapply(kandidat_K, function(k) {
  set.seed(2561 + k)
  km_z  <- kmeans(Z25_klasik, centers = k, nstart = 50, iter.max = 100)
  pam_z <- cluster::pam(Z25_klasik, k = k)
  gmm_z <- mclust::Mclust(Z25_klasik, G = k, verbose = FALSE)

  km_r  <- kmeans(Z25_robust, centers = k, nstart = 50, iter.max = 100)
  pam_r <- cluster::pam(Z25_robust, k = k)
  gmm_r <- mclust::Mclust(Z25_robust, G = k, verbose = FALSE)

  d_z <- dist(Z25_klasik)
  d_r <- dist(Z25_robust)

  data.frame(
    K              = k,
    sil_kmeans_z   = round(mean(cluster::silhouette(km_z$cluster, d_z)[, 3]), 4),
    sil_pam_z      = round(mean(cluster::silhouette(pam_z$clustering, d_z)[, 3]), 4),
    sil_gmm_z      = round(mean(cluster::silhouette(gmm_z$classification, d_z)[, 3]), 4),
    bic_gmm_z      = round(gmm_z$bic, 2),
    sil_kmeans_rob = round(mean(cluster::silhouette(km_r$cluster, d_r)[, 3]), 4),
    sil_pam_rob    = round(mean(cluster::silhouette(pam_r$clustering, d_r)[, 3]), 4),
    sil_gmm_rob    = round(mean(cluster::silhouette(gmm_r$classification, d_r)[, 3]), 4),
    bic_gmm_rob    = round(gmm_r$bic, 2)
  )
}) |> bind_rows()

write.csv(tabel_seleksi_K, file.path(dir_tabel, "02_seleksi_jumlah_klaster.csv"), row.names = FALSE)

# K = 3 dipilih untuk membandingkan profil wilayah pada keenam kombinasi.
# Pada Median-MAD, Silhouette PAM tertinggi pada K = 2 dan BIC GMM pada K = 4.
# Saat seleksi K, PAM memakai Euclidean dan GMM memakai kandidat bawaan mclust.
# Pada model akhir, PAM Median-MAD memakai Manhattan dan GMM dibatasi pada
# empat struktur kovarians. Silhouette tetap dihitung dengan jarak Euclidean.
K_utama <- 3

# 4.2 Fungsi pembungkus pemodelan untuk menjalankan ketiga package secara seragam
jalankan_tiga_klaster <- function(Z_mat, nama_skala, data_ref, K = 3, seed_val = 2561) {
  set.seed(seed_val)
  fit_km  <- stats::kmeans(Z_mat, centers = K, nstart = 50, iter.max = 100)
  # K-Medoids menggunakan jarak Manhattan pada skema Robust agar makin tahan pencilan
  metrik_pam <- ifelse(grepl("Robust", nama_skala), "manhattan", "euclidean")
  fit_pam <- cluster::pam(Z_mat, k = K, metric = metrik_pam)
  fit_gmm <- mclust::Mclust(Z_mat, G = K, modelNames = c("EEI", "VEI", "VVI", "EEE"), verbose = FALSE)

  list(
    kmeans   = buat_evaluasi_klaster("K-Means", nama_skala, Z_mat, data_ref,
                                     fit_km$cluster, NULL, fit_km),
    kmedoids = buat_evaluasi_klaster("K-Medoids (PAM)", nama_skala, Z_mat, data_ref,
                                     fit_pam$clustering, NULL, fit_pam),
    gmm      = buat_evaluasi_klaster("GMM (Algoritma EM)", nama_skala, Z_mat, data_ref,
                                     fit_gmm$classification, fit_gmm$z, fit_gmm)
  )
}

hasil_klasik <- jalankan_tiga_klaster(Z25_klasik, "Z-Score Klasik", fsva_2025, K = K_utama)
hasil_robust <- jalankan_tiga_klaster(Z25_robust, "Median-MAD Robust", fsva_2025, K = K_utama)

semua_model <- list(
  KM_ZScore  = hasil_klasik$kmeans,
  PAM_ZScore = hasil_klasik$kmedoids,
  GMM_ZScore = hasil_klasik$gmm,
  KM_Robust  = hasil_robust$kmeans,
  PAM_Robust = hasil_robust$kmedoids,
  GMM_Robust = hasil_robust$gmm
)

# Menampilkan ringkasan menggunakan generic method S3 print()
for (nm in names(semua_model)) {
  print(semua_model[[nm]])
}

# 4.3 Tabel Perbandingan Kinerja & Kesesuaian Eksternal ke-6 Kombinasi Model
# Kita mengukur Silhouette, daya jelas terhadap variasi IKP resmi (R^2 ANOVA IKP),
# serta kesesuaian dengan kategori Prioritas Komposit Bapanas (1-2, 3-4, 5-6).
zona_bapanas <- ifelse(fsva_2025$prioritas_komposit <= 2, 1,
                ifelse(fsva_2025$prioritas_komposit <= 4, 2, 3))

tabel_perbandingan_model <- lapply(names(semua_model), function(kode) {
  m  <- semua_model[[kode]]
  r2_ikp <- summary(lm(fsva_2025$ikp ~ factor(m$cluster)))$r.squared
  ari_bapanas <- mclust::adjustedRandIndex(m$cluster, zona_bapanas)
  data.frame(
    kode_model      = kode,
    metode          = m$nama_metode,
    standardisasi   = m$skema_skala,
    n_klaster_1     = m$ukuran_klaster[1],
    n_klaster_2     = m$ukuran_klaster[2],
    n_klaster_3     = m$ukuran_klaster[3],
    rata_silhouette = round(m$rata_silhouette, 4),
    r2_terhadap_ikp = round(r2_ikp, 4),
    ari_zona_bapanas = round(ari_bapanas, 4),
    ikp_klaster_1   = round(m$rata_ikp[1], 2),
    ikp_klaster_2   = round(m$rata_ikp[2], 2),
    ikp_klaster_3   = round(m$rata_ikp[3], 2)
  )
}) |> bind_rows()

write.csv(
  tabel_perbandingan_model,
  file.path(dir_tabel, "03_perbandingan_6_model_klaster.csv"),
  row.names = FALSE
)

# 4.4 Matriks Kesepakatan Antar-Metode (Pairwise Adjusted Rand Index)
mat_ari <- outer(names(semua_model), names(semua_model), Vectorize(function(a, b) {
  round(mclust::adjustedRandIndex(semua_model[[a]]$cluster, semua_model[[b]]$cluster), 3)
}))
dimnames(mat_ari) <- list(names(semua_model), names(semua_model))
write.csv(as.data.frame(mat_ari), file.path(dir_tabel, "04_matriks_kesepakatan_ari.csv"))

# 4.5 Rata-rata 12 indikator dalam satuan asli untuk tiga model pada Gambar 4.
# Median Z-Score pada Gambar 5 dihitung terpisah untuk PAM Median-MAD.
buat_profil_klaster <- function(obj_klaster, label_model) {
  fsva_2025 |>
    mutate(klaster = obj_klaster$cluster) |>
    group_by(klaster) |>
    summarise(
      model      = label_model,
      n_wilayah  = n(),
      rata_ikp   = round(mean(ikp), 2),
      across(all_of(fitur_pangan), ~ round(mean(.x), 2)),
      .groups = "drop"
    )
}

tabel_profil <- bind_rows(
  buat_profil_klaster(semua_model$KM_ZScore,  "K-Means (Z-Score)"),
  buat_profil_klaster(semua_model$PAM_Robust, "K-Medoids / PAM (Median-MAD)"),
  buat_profil_klaster(semua_model$GMM_Robust, "GMM-EM (Median-MAD)")
)
write.csv(tabel_profil, file.path(dir_tabel, "05_profil_indikator_klaster.csv"), row.names = FALSE)

# Mengetahui kabupaten/kota aktual yang terpilih menjadi titik pusat (Medoid) pada PAM Robust
idx_medoid <- semua_model$PAM_Robust$model_asli$id.med
urutan_pam <- urutkan_label_kerentanan(
  semua_model$PAM_Robust$model_asli$clustering, fsva_2025
)$urutan_asal
idx_medoid_urut <- idx_medoid[urutan_pam]

tabel_medoid <- fsva_2025[idx_medoid_urut, c("kode_wilayah", "provinsi", "kabupaten_kota",
                                             "ikp", "prioritas_komposit", "miskin", "pou",
                                             "pph", "stunting")] |>
  mutate(representasi_klaster = c("Klaster 1 (Rentan Tinggi)",
                                  "Klaster 2 (Agraris Tahan-Menengah)",
                                  "Klaster 3 (Perkotaan Tahan Akses & Gizi)"),
         .before = 1)
write.csv(tabel_medoid, file.path(dir_tabel, "06_wilayah_medoid_representatif.csv"), row.names = FALSE)

cat(">>> [SECTION 4] Pemodelan dan perbandingan K-Means, K-Medoids, & GMM selesai.\n")


# ==============================================================================
# SECTION 5: KUANTIFIKASI KETIDAKPASTIAN (UNCERTAINTY QUANTIFICATION / UQ)
# Materi STA2561: Resampling (Bootstrap dan Jackknife) & Model Campuran (EM)
# ------------------------------------------------------------------------------
# Kita mengukur ketidakpastian pengelompokan dari tiga sudut pandang pelengkap:
# 1) Model-Based UQ (GMM-EM) : Peluang keanggotaan & Normalized Entropy tiap wilayah.
# 2) Bootstrap Stability UQ  : Mengambil sampel ulang B = 150 kali dengan pengembalian
#    untuk menghitung stabilitas global (ARI), stabilitas per klaster (Jaccard),
#    serta ketidakpastian konsensus Bootstrap tingkat kabupaten/kota.
# 3) Jackknife Provinsi      : Menyisihkan 1 provinsi secara bergantian (38 kali)
#    untuk menguji apakah struktur klaster nasional bergantung pada satu provinsi.
# ==============================================================================

# 5.1 Fungsi Prediksi Keanggotaan Klaster ke Seluruh 514 Wilayah dari Model Hasil Bootstrap
prediksi_ke_populasi <- function(metode, Z_boot, Z_penuh, data_boot, data_penuh,
                                 K = 3, skema = "zscore") {
  if (metode == "kmeans") {
    fit <- stats::kmeans(Z_boot, centers = K, nstart = 20, iter.max = 80)
    # Menentukan pusat terdekat bagi seluruh 514 wilayah
    dmat <- flexclust::dist2(Z_penuh, fit$centers, method = "euclidean")
    cl_raw <- max.col(-dmat, ties.method = "first")
  } else if (metode == "kmedoids") {
    metrik <- ifelse(skema == "robust", "manhattan", "euclidean")
    fit <- cluster::pam(Z_boot, k = K, metric = metrik)
    dmat <- flexclust::dist2(Z_penuh, fit$medoids,
                             method = ifelse(metrik == "manhattan", "manhattan", "euclidean"))
    cl_raw <- max.col(-dmat, ties.method = "first")
  } else if (metode == "gmm") {
    # Menggunakan model kovarians diagonal/elipsoidal mclust yang cepat & stabil di bootstrap
    fit <- mclust::Mclust(Z_boot, G = K, modelNames = c("EEI", "VEI", "VVI", "EEE"),
                          verbose = FALSE)
    if (is.null(fit)) fit <- mclust::Mclust(Z_boot, G = K, modelNames = "EEI", verbose = FALSE)
    cl_raw <- predict(fit, newdata = Z_penuh)$classification
  }
  urutkan_label_kerentanan(cl_raw, data_penuh)$cluster
}

# Fungsi Indeks Jaccard per Klaster (mengukur kemiripan anggota Klaster k asli vs bootstrap)
jaccard_per_klaster <- function(cl_asli, cl_boot, K = 3) {
  sapply(seq_len(K), function(k) {
    a <- cl_asli == k
    b <- cl_boot == k
    irisan   <- sum(a & b)
    gabungan <- sum(a | b)
    if (gabungan == 0) return(NA_real_) else return(irisan / gabungan)
  })
}

# Bootstrap dan Jackknife menggunakan standardisasi data awal. Prediksi
# dievaluasi pada seluruh 514 wilayah, termasuk yang tidak terpilih.
# 5.2 Menjalankan Resampling Bootstrap (B = 150 replikasi)
B_boot <- 150
set.seed(256105)

konfigurasi_uq <- list(
  list(kode = "KM_ZScore",  metode = "kmeans",   Z = Z25_klasik, skema = "zscore", nama = "K-Means (Z-Score)"),
  list(kode = "PAM_ZScore", metode = "kmedoids", Z = Z25_klasik, skema = "zscore", nama = "K-Medoids (Z-Score)"),
  list(kode = "GMM_ZScore", metode = "gmm",      Z = Z25_klasik, skema = "zscore", nama = "GMM-EM (Z-Score)"),
  list(kode = "KM_Robust",  metode = "kmeans",   Z = Z25_robust, skema = "robust", nama = "K-Means (Median-MAD)"),
  list(kode = "PAM_Robust", metode = "kmedoids", Z = Z25_robust, skema = "robust", nama = "K-Medoids (Median-MAD)"),
  list(kode = "GMM_Robust", metode = "gmm",      Z = Z25_robust, skema = "robust", nama = "GMM-EM (Median-MAD)")
)

cat(">>> [SECTION 5] Menjalankan Bootstrap Cluster Stability (B =", B_boot, "replikasi)...\n")

hasil_boot_list <- lapply(konfigurasi_uq, function(cfg) {
  cl_acuan <- semua_model[[cfg$kode]]$cluster
  n_obs    <- nrow(cfg$Z)

  mat_pred_boot <- matrix(NA_integer_, nrow = n_obs, ncol = B_boot)
  vec_ari       <- numeric(B_boot)
  mat_jaccard   <- matrix(NA_real_, nrow = B_boot, ncol = K_utama)

  for (b in seq_len(B_boot)) {
    idx_b   <- sample.int(n_obs, size = n_obs, replace = TRUE)
    cl_b    <- prediksi_ke_populasi(cfg$metode, cfg$Z[idx_b, ], cfg$Z,
                                    fsva_2025[idx_b, ], fsva_2025,
                                    K = K_utama, skema = cfg$skema)
    mat_pred_boot[, b] <- cl_b
    vec_ari[b]         <- mclust::adjustedRandIndex(cl_acuan, cl_b)
    mat_jaccard[b, ]   <- jaccard_per_klaster(cl_acuan, cl_b, K = K_utama)
  }

  # Peluang konsensus Bootstrap tiap wilayah: proporsi ulangan bootstrap di mana
  # kabupaten/kota i tetap ditempatkan pada klaster utamanya (cl_acuan[i])
  konsensus_wilayah <- rowMeans(mat_pred_boot == cl_acuan)
  uq_boot_wilayah   <- 1 - konsensus_wilayah

  list(
    ringkasan = data.frame(
      kode_model     = cfg$kode,
      model          = cfg$nama,
      mean_ari       = round(mean(vec_ari), 4),
      median_ari     = round(median(vec_ari), 4),
      sd_ari         = round(sd(vec_ari), 4),
      ci95_bawah_ari = round(unname(quantile(vec_ari, 0.025)), 4),
      ci95_atas_ari  = round(unname(quantile(vec_ari, 0.975)), 4),
      jaccard_k1     = round(mean(mat_jaccard[, 1], na.rm = TRUE), 4),
      jaccard_k2     = round(mean(mat_jaccard[, 2], na.rm = TRUE), 4),
      jaccard_k3     = round(mean(mat_jaccard[, 3], na.rm = TRUE), 4),
      rata_konsensus = round(mean(konsensus_wilayah), 4)
    ),
    rata_jaccard = mean(colMeans(mat_jaccard, na.rm = TRUE)),
    ari_draws = data.frame(kode_model = cfg$kode, model = cfg$nama, ari = vec_ari),
    konsensus = konsensus_wilayah,
    uq_boot   = uq_boot_wilayah
  )
})
names(hasil_boot_list) <- sapply(konfigurasi_uq, `[[`, "kode")

tabel_boot_ringkas <- bind_rows(lapply(hasil_boot_list, `[[`, "ringkasan"))
tabel_boot_draws   <- bind_rows(lapply(hasil_boot_list, `[[`, "ari_draws"))

write.csv(tabel_boot_ringkas, file.path(dir_tabel, "07_stabilitas_bootstrap_model.csv"), row.names = FALSE)

# 5.3 Delete-One-Province Jackknife (Menyisihkan 1 Provinsi Bergantian, 38 Kali)
daftar_prov <- unique(fsva_2025$provinsi)
tabel_jackknife <- lapply(daftar_prov, function(pr) {
  idx_keep <- which(fsva_2025$provinsi != pr)
  cl_km_j  <- prediksi_ke_populasi("kmeans",   Z25_klasik[idx_keep, ], Z25_klasik,
                                   fsva_2025[idx_keep, ], fsva_2025, K = K_utama, skema = "zscore")
  cl_pam_j <- prediksi_ke_populasi("kmedoids", Z25_robust[idx_keep, ], Z25_robust,
                                   fsva_2025[idx_keep, ], fsva_2025, K = K_utama, skema = "robust")
  cl_gmm_j <- prediksi_ke_populasi("gmm",      Z25_robust[idx_keep, ], Z25_robust,
                                   fsva_2025[idx_keep, ], fsva_2025, K = K_utama, skema = "robust")
  data.frame(
    provinsi_disisihkan = pr,
    n_kabkota_prov      = sum(fsva_2025$provinsi == pr),
    ari_jack_km_zscore  = round(mclust::adjustedRandIndex(semua_model$KM_ZScore$cluster, cl_km_j), 4),
    ari_jack_pam_robust = round(mclust::adjustedRandIndex(semua_model$PAM_Robust$cluster, cl_pam_j), 4),
    ari_jack_gmm_robust = round(mclust::adjustedRandIndex(semua_model$GMM_Robust$cluster, cl_gmm_j), 4)
  )
}) |> bind_rows()

write.csv(tabel_jackknife, file.path(dir_tabel, "08_sensitivitas_jackknife_provinsi.csv"), row.names = FALSE)

# 5.4 Menyusun Tabel Ketidakpastian Tingkat Kabupaten/Kota ("Wilayah Abu-Abu")
# Menggabungkan hasil pengelompokan, peluang GMM, entropi GMM, & konsensus Bootstrap
tabel_uq_wilayah <- fsva_2025 |>
  select(kode_wilayah, provinsi, kabupaten_kota, jenis_wilayah, ikp, prioritas_komposit,
         miskin, pou, pph, stunting) |>
  mutate(
    klaster_km_zscore      = semua_model$KM_ZScore$cluster,
    klaster_pam_robust     = semua_model$PAM_Robust$cluster,
    klaster_gmm_robust     = semua_model$GMM_Robust$cluster,
    peluang_k1_gmm         = round(semua_model$GMM_Robust$prob[, 1], 4),
    peluang_k2_gmm         = round(semua_model$GMM_Robust$prob[, 2], 4),
    peluang_k3_gmm         = round(semua_model$GMM_Robust$prob[, 3], 4),
    entropi_gmm            = round(semua_model$GMM_Robust$entropi, 4),
    uq_gmm                 = round(semua_model$GMM_Robust$ketidakpastian, 4),
    konsensus_boot_pam     = round(hasil_boot_list$PAM_Robust$konsensus, 4),
    uq_boot_pam            = round(hasil_boot_list$PAM_Robust$uq_boot, 4),
    konsensus_boot_km      = round(hasil_boot_list$KM_ZScore$konsensus, 4),
    status_kesepakatan_3m  = (klaster_km_zscore == klaster_pam_robust) &
                             (klaster_pam_robust == klaster_gmm_robust)
  )

write.csv(tabel_uq_wilayah, file.path(dir_tabel, "09_ketidakpastian_klaster_514_wilayah.csv"), row.names = FALSE)

# Menyimpan 15 kabupaten/kota dengan ketidakpastian keanggotaan tertinggi ("Wilayah Abu-Abu")
top_abu_abu <- tabel_uq_wilayah |>
  arrange(desc(entropi_gmm), desc(uq_boot_pam)) |>
  head(15)
write.csv(top_abu_abu, file.path(dir_tabel, "10_top15_wilayah_abu_abu_ketidakpastian.csv"), row.names = FALSE)

cat(">>> [SECTION 5] Evaluasi UQ (Entropy GMM, Bootstrap, & Jackknife Provinsi) selesai.\n")


# ==============================================================================
# SECTION 6: SIMULASI MONTE CARLO KETAHANAN (ROBUSTNESS) TERHADAP PENCILAN
# Materi STA2561: Pembangkitan Bilangan Acak & Metode Simulasi Monte Carlo
# ------------------------------------------------------------------------------
# Bandingkan ketahanan enam kombinasi metode dan skala per tingkat kontaminasi.
# - Sebagian kecil wilayah dipilih secara acak (tingkat kontaminasi 0%, 2%, 5%,
#   10%, dan 15%) lalu diberi gangguan ekstrem (+5 hingga +8 simpangan baku
#   pada kemiskinan, variasi harga, PoU, rumah tangga tanpa air bersih dan NCPR).
# - Standardisasi dan algoritma clustering diestimasi ulang pada data tercemar.
# - Kita mengukur seberapa konsisten hasil pengelompokan pada wilayah yang TIDAK
#   tercemar dibandingkan klaster aslinya menggunakan Adjusted Rand Index (ARI).
# ==============================================================================

tingkat_kontaminasi <- c(0.00, 0.02, 0.05, 0.10, 0.15)
R_mc <- 60
set.seed(256106)

cat(">>> [SECTION 6] Menjalankan Simulasi Monte Carlo Kontaminasi Pencilan (R =", R_mc, ")...\n")

sd_asli <- sapply(X25_raw, sd)
kol_gangguan <- c("miskin", "cvharga", "pou", "tnpair", "ncpr")

hasil_mc_raw <- lapply(tingkat_kontaminasi, function(eps) {
  n_obs  <- nrow(X25_raw)
  n_cemar <- round(eps * n_obs)

  replikasi_df <- lapply(seq_len(R_mc), function(r) {
    X_sim <- X25_raw
    if (n_cemar > 0) {
      idx_cemar <- sample.int(n_obs, size = n_cemar, replace = FALSE)
      idx_bersih <- setdiff(seq_len(n_obs), idx_cemar)
      # Menyuntikkan gangguan nilai ekstrem positif (5 s.d. 8 SD) pada wilayah tercemar
      for (kol in kol_gangguan) {
        lonjakan <- runif(n_cemar, min = 5, max = 8) * sd_asli[kol]
        X_sim[idx_cemar, kol] <- X_sim[idx_cemar, kol] + lonjakan
      }
    } else {
      idx_bersih <- seq_len(n_obs)
    }

    # Menghitung ulang standardisasi dari awal pada data yang telah tercemar
    Z_sim_z <- standardisasi_pangan(X_sim, metode = "zscore")
    Z_sim_r <- standardisasi_pangan(X_sim, metode = "robust")

    if (n_cemar > 0) {
      km_z <- stats::kmeans(Z_sim_z, centers = K_utama, nstart = 25, iter.max = 100)$cluster
    } else {
      set.seed(2561)
      km_z <- stats::kmeans(Z_sim_z, centers = K_utama, nstart = 50, iter.max = 100)$cluster
    }
    pam_z <- cluster::pam(Z_sim_z, k = K_utama, metric = "euclidean")$clustering
    gmm_z <- mclust::Mclust(Z_sim_z, G = K_utama, modelNames = c("EEI", "VEI", "VVI", "EEE"),
                            verbose = FALSE)$classification

    km_r  <- stats::kmeans(Z_sim_r, centers = K_utama, nstart = 50, iter.max = 100)$cluster
    pam_r <- cluster::pam(Z_sim_r, k = K_utama, metric = "manhattan")$clustering
    gmm_r <- mclust::Mclust(Z_sim_r, G = K_utama, modelNames = c("EEI", "VEI", "VVI", "EEE"),
                            verbose = FALSE)$classification

    data.frame(
      kontaminasi_persen = eps * 100,
      replikasi          = r,
      KM_ZScore  = mclust::adjustedRandIndex(semua_model$KM_ZScore$cluster[idx_bersih],  km_z[idx_bersih]),
      PAM_ZScore = mclust::adjustedRandIndex(semua_model$PAM_ZScore$cluster[idx_bersih], pam_z[idx_bersih]),
      GMM_ZScore = mclust::adjustedRandIndex(semua_model$GMM_ZScore$cluster[idx_bersih], gmm_z[idx_bersih]),
      KM_Robust  = mclust::adjustedRandIndex(semua_model$KM_Robust$cluster[idx_bersih],  km_r[idx_bersih]),
      PAM_Robust = mclust::adjustedRandIndex(semua_model$PAM_Robust$cluster[idx_bersih], pam_r[idx_bersih]),
      GMM_Robust = mclust::adjustedRandIndex(semua_model$GMM_Robust$cluster[idx_bersih], gmm_r[idx_bersih])
    )
  }) |> bind_rows()
  replikasi_df
}) |> bind_rows()

tabel_mc_ringkas <- hasil_mc_raw |>
  pivot_longer(
    cols      = c(KM_ZScore, PAM_ZScore, GMM_ZScore, KM_Robust, PAM_Robust, GMM_Robust),
    names_to  = "kode_model",
    values_to = "ari_pemulihan"
  ) |>
  group_by(kontaminasi_persen, kode_model) |>
  summarise(
    mean_ari = round(mean(ari_pemulihan), 4),
    sd_ari   = round(sd(ari_pemulihan), 4),
    mcse_ari = round(sd(ari_pemulihan) / sqrt(n()), 4),
    q25_ari  = round(quantile(ari_pemulihan, 0.25), 4),
    q75_ari  = round(quantile(ari_pemulihan, 0.75), 4),
    .groups  = "drop"
  )

write.csv(tabel_mc_ringkas, file.path(dir_tabel, "11_simulasi_montecarlo_robustness.csv"), row.names = FALSE)
# Ringkasan untuk laporan dan notebook. Hindari pembulatan bertingkat dari
# CSV 03, 07 dan 11. Satu baris untuk setiap kombinasi model dan skala.
urutan_laporan <- c("KM_ZScore", "KM_Robust", "PAM_ZScore", "PAM_Robust",
                    "GMM_ZScore", "GMM_Robust")
stopifnot(nrow(hasil_mc_raw) == R_mc * length(tingkat_kontaminasi),
          all(table(hasil_mc_raw$kontaminasi_persen) == R_mc),
          nrow(tabel_jackknife) == length(daftar_prov))
tabel_laporan <- lapply(urutan_laporan, function(id) {
  m <- semua_model[[id]]
  b <- hasil_boot_list[[id]]
  ari <- b$ari_draws$ari
  stopifnot(length(ari) == B_boot, sum(m$ukuran_klaster) == nrow(fsva_2025))
  mc <- tapply(hasil_mc_raw[[id]], hasil_mc_raw$kontaminasi_persen, mean)
  data.frame(
    kode_model = id,
    model = unname(c(KM = "K-Means", PAM = "K-Medoids", GMM = "GMM")[sub("_.*", "", id)]),
    skala = if (endsWith(id, "_Robust")) "Median-MAD" else "Z-Score",
    anggota = paste(m$ukuran_klaster, collapse = " / "),
    silhouette = m$rata_silhouette,
    r2_persen = 100 * summary(lm(ikp ~ factor(m$cluster), data = fsva_2025))$r.squared,
    ikp = paste(sprintf("%.2f", m$rata_ikp), collapse = " / "),
    ari_mean = mean(ari), ari_median = median(ari),
    bawah = unname(quantile(ari, 0.025)), atas = unname(quantile(ari, 0.975)),
    jaccard = b$rata_jaccard, konsensus_persen = 100 * mean(b$konsensus),
    as.list(setNames(as.numeric(mc), paste0("mc_", names(mc))))
  )
}) |> bind_rows()
stopifnot(!anyNA(tabel_laporan))
write.csv(tabel_laporan, file.path(dir_tabel, "14_ringkasan_laporan.csv"), row.names = FALSE)

cat(">>> [SECTION 6] Simulasi Monte Carlo selesai.\n")


# ==============================================================================
# SECTION 7: PEMETAAN SEBARAN REGIONAL KEPULAUAN & KESESUAIAN PRIORITAS BAPANAS
# Materi STA2561: Data Wrangling Lanjutan & Agregasi Multidimensi
# ------------------------------------------------------------------------------
# Pada bagian ini kita memetakan hasil pengelompokan K-Medoids (Median-MAD)
# beserta ukuran ketidakpastian (Entropi GMM & Konsensus Bootstrap) pada data
# FSVA 2025 berdasarkan:
# 1) Tujuh gugus kepulauan utama Indonesia (Sumatera s.d. Tanah Papua)
# 2) Kategori Prioritas Komposit resmi Badan Pangan Nasional (Prioritas 1 s.d. 6)
#    serta jenis wilayah administratif (Kabupaten vs Kota).
# ==============================================================================

tabel_regional_2025 <- tabel_uq_wilayah |>
  mutate(gugus_pulau = fsva_2025$gugus_pulau) |>
  group_by(gugus_pulau) |>
  summarise(
    n_wilayah           = n(),
    rata_ikp            = round(mean(ikp), 2),
    rata_pou            = round(mean(pou), 2),
    n_klaster_1         = sum(klaster_pam_robust == 1),
    n_klaster_2         = sum(klaster_pam_robust == 2),
    n_klaster_3         = sum(klaster_pam_robust == 3),
    persen_klaster_1    = round(100 * mean(klaster_pam_robust == 1), 1),
    n_wilayah_abu_abu   = sum(entropi_gmm >= 0.50),
    rata_entropi_gmm    = round(mean(entropi_gmm), 3),
    rata_konsensus_boot = round(100 * mean(konsensus_boot_pam), 1),
    .groups = "drop"
  )

write.csv(
  tabel_regional_2025,
  file.path(dir_tabel, "12_distribusi_regional_kepulauan_2025.csv"),
  row.names = FALSE
)

tabel_silang_prioritas <- tabel_uq_wilayah |>
  group_by(prioritas_komposit) |>
  summarise(
    n_total          = n(),
    rata_ikp         = round(mean(ikp), 2),
    n_klaster_1      = sum(klaster_pam_robust == 1),
    n_klaster_2      = sum(klaster_pam_robust == 2),
    n_klaster_3      = sum(klaster_pam_robust == 3),
    n_kabupaten      = sum(jenis_wilayah == "Kabupaten"),
    n_kota           = sum(jenis_wilayah == "Kota"),
    n_abu_abu        = sum(entropi_gmm >= 0.50),
    .groups = "drop"
  )

write.csv(
  tabel_silang_prioritas,
  file.path(dir_tabel, "13_tabulasi_silang_prioritas_bapanas_2025.csv"),
  row.names = FALSE
)

cat(">>> [SECTION 7] Pemetaan regional kepulauan & tabulasi silang Prioritas Bapanas 2025 selesai.\n")


# ==============================================================================
# SECTION 8: PEMBUATAN VISUALISASI DATA BERKUALITAS PUBLIKASI (300 DPI)
# Materi STA2561: Visualisasi Data (ggplot2, patchwork, corrplot)
# ------------------------------------------------------------------------------
# Seluruh grafik disimpan dalam resolusi tinggi (300 DPI) dengan judul, label,
# dan warna ramah pembaca agar siap disematkan ke dalam Laporan Akademis (.pdf
# dan .docx) maupun ditampilkan di repositori GitHub.
# ==============================================================================

tema_akademis <- theme_minimal(base_size = 11) +
  theme(
    plot.title       = element_text(face = "bold", size = 12, color = "#1B2A4A"),
    plot.subtitle    = element_text(size = 9.5, color = "#4A5568"),
    axis.title       = element_text(face = "bold", size = 10),
    strip.text       = element_text(face = "bold", size = 10),
    legend.position  = "bottom",
    panel.grid.minor = element_blank()
  )

palet_klaster <- c(
  "Klaster 1: Rentan Tinggi"                = "#D95F02",
  "Klaster 2: Agraris Tahan-Menengah"       = "#E6AB02",
  "Klaster 3: Perkotaan Tahan Akses & Gizi" = "#1B9E77"
)

# --- GRAFIK 1: Distribusi & Pencilan 12 Indikator FSVA 2025 + Matriks Korelasi ---
df_long_eda <- fsva_2025 |>
  select(all_of(fitur_pangan)) |>
  mutate(across(everything(), ~ as.numeric(scale(.x)))) |>
  pivot_longer(everything(), names_to = "indikator", values_to = "z_val") |>
  mutate(nama = factor(label_indikator[indikator], levels = rev(unname(label_indikator))))

p_box_eda <- ggplot(df_long_eda, aes(x = z_val, y = nama)) +
  geom_boxplot(fill = "#3182CE", alpha = 0.35, outlier.color = "#C53030",
               outlier.size = 1.3, outlier.alpha = 0.7, width = 0.6) +
  geom_vline(xintercept = c(-3, 3), linetype = "dashed", color = "#C53030", linewidth = 0.5) +
  labs(
    title    = "Sebaran dan Keberadaan Nilai Ekstrem (Pencilan) pada 12 Indikator FSVA 2025",
    subtitle = "Titik merah menunjukkan pencilan menurut pagar Tukey (1,5 IQR). Garis putus-putus menunjukkan batas +/- 3 SD.",
    x        = "Nilai Terstandardisasi (Z-Score)",
    y        = NULL
  ) +
  tema_akademis

ggsave(file.path(dir_grafik, "fig01_eda_sebaran_pencilan.png"), p_box_eda,
       width = 9.5, height = 5.6, dpi = 300, bg = "white")

png(file.path(dir_grafik, "fig02_matriks_korelasi_indikator.png"),
    width = 2400, height = 2100, res = 300)
kor_mat <- cor(X25_raw, method = "spearman")
colnames(kor_mat) <- toupper(colnames(kor_mat))
rownames(kor_mat) <- toupper(rownames(kor_mat))
corrplot::corrplot(
  kor_mat, method = "color", type = "upper", addCoef.col = "black",
  number.cex = 0.72, tl.col = "#1B2A4A", tl.srt = 35, diag = FALSE,
  col = colorRampPalette(c("#C53030", "#FFFFFF", "#2B6CB0"))(200),
  title = "Matriks Korelasi Spearman Antar-12 Indikator Ketahanan Pangan (FSVA 2025)",
  mar = c(0, 0, 2.2, 0)
)
dev.off()

# --- GRAFIK 3: Evaluasi Pemilihan Jumlah Klaster K = 2 s.d. 6 ---
df_sil_long <- tabel_seleksi_K |>
  select(K, sil_kmeans_z, sil_pam_rob, sil_gmm_rob) |>
  pivot_longer(-K, names_to = "metode", values_to = "silhouette") |>
  mutate(metode = recode(metode,
    sil_kmeans_z = "K-Means (Z-Score)",
    sil_pam_rob  = "K-Medoids / PAM (Median-MAD)",
    sil_gmm_rob  = "GMM-EM (Median-MAD)"
  ))

p_sel1 <- ggplot(df_sil_long, aes(x = K, y = silhouette, color = metode, shape = metode)) +
  geom_line(linewidth = 0.9) +
  geom_point(size = 2.8) +
  geom_vline(xintercept = 3, linetype = "dashed", color = "#2D3748") +
  scale_x_continuous(breaks = 2:6) +
  scale_color_manual(values = c("#2B6CB0", "#D95F02", "#1B9E77")) +
  labs(title = "A. Rata-Rata Lebar Silhouette", x = "Jumlah Klaster (K)",
       y = "Skor Silhouette", color = NULL, shape = NULL) +
  tema_akademis

p_sel2 <- ggplot(tabel_seleksi_K, aes(x = K, y = bic_gmm_rob)) +
  geom_line(linewidth = 0.9, color = "#1B9E77") +
  geom_point(size = 2.8, color = "#1B9E77") +
  geom_vline(xintercept = 3, linetype = "dashed", color = "#2D3748") +
  scale_x_continuous(breaks = 2:6) +
  labs(title = "B. Kriteria Informasi Bayesian (BIC) GMM", x = "Jumlah Klaster (K)",
       y = "Nilai BIC mclust (Lebih Tinggi = Lebih Baik)") +
  tema_akademis

p_seleksi <- (p_sel1 | p_sel2) +
  plot_annotation(
    title    = "Evaluasi Penentuan Jumlah Klaster (K = 2 s.d. 6) pada Data FSVA 2025",
    subtitle = "Skala Median-MAD dengan jarak Euclidean untuk PAM dan kandidat bawaan mclust untuk GMM. K = 3 dipilih untuk perbandingan profil.",
    theme    = theme(plot.title = element_text(face = "bold", size = 12.5, color = "#1B2A4A"),
                     plot.subtitle = element_text(size = 9.5, color = "#4A5568"))
  )

ggsave(file.path(dir_grafik, "fig03_seleksi_jumlah_klaster.png"), p_seleksi,
       width = 9.8, height = 4.6, dpi = 300, bg = "white")

# --- GRAFIK 4: Peta Proyeksi PCA Perbandingan K-Means vs K-Medoids vs GMM ---
p_km  <- plot(semua_model$KM_ZScore,  judul = "A. K-Means (Z-Score Klasik)")
p_pam <- plot(semua_model$PAM_Robust, judul = "B. K-Medoids / PAM (Median-MAD Robust)")
p_gmm <- plot(semua_model$GMM_Robust, judul = "C. GMM via EM (Median-MAD Probabilistik)")

p_pca_tiga <- (p_km | p_pam | p_gmm) +
  plot_layout(guides = "collect") &
  theme(legend.position = "bottom")

ggsave(file.path(dir_grafik, "fig04_perbandingan_pca_3metode.png"), p_pca_tiga,
       width = 12.0, height = 4.7, dpi = 300, bg = "white")

# --- GRAFIK 5: Profil Karakteristik 12 Indikator & Validasi Eksternal terhadap IKP ---
nama_klaster_3 <- c("Klaster 1: Rentan Tinggi",
                    "Klaster 2: Agraris Tahan-Menengah",
                    "Klaster 3: Perkotaan Tahan Akses & Gizi")

df_profil_plot <- as.data.frame(Z25_klasik) |>
  mutate(Klaster = factor(semua_model$PAM_Robust$cluster, levels = 1:3, labels = nama_klaster_3)) |>
  pivot_longer(-Klaster, names_to = "indikator", values_to = "z") |>
  group_by(Klaster, indikator) |>
  summarise(median_z = median(z), .groups = "drop") |>
  mutate(nama = factor(toupper(indikator), levels = toupper(fitur_pangan)))

p_prof1 <- ggplot(df_profil_plot, aes(x = nama, y = median_z, color = Klaster, group = Klaster)) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "gray55") +
  geom_line(linewidth = 1.0) +
  geom_point(size = 2.6) +
  scale_color_manual(values = palet_klaster) +
  labs(
    title = "A. Profil Median 12 Indikator per Klaster (K-Medoids Robust)",
    x = "Indikator Ketahanan Pangan FSVA", y = "Skor Terstandardisasi (Acuan Nasional = 0)",
    color = NULL
  ) +
  tema_akademis +
  theme(axis.text.x = element_text(angle = 30, hjust = 1))

df_ikp_box <- fsva_2025 |>
  mutate(Klaster = factor(semua_model$PAM_Robust$cluster, levels = 1:3, labels = nama_klaster_3))

p_prof2 <- ggplot(df_ikp_box, aes(x = Klaster, y = ikp, fill = Klaster)) +
  geom_boxplot(alpha = 0.75, width = 0.55, outlier.size = 1.3) +
  scale_fill_manual(values = palet_klaster) +
  scale_x_discrete(labels = c("K1:\nRentan Tinggi", "K2:\nAgraris", "K3:\nPerkotaan Maju")) +
  labs(
    title = "B. Kesesuaian dengan Skor IKP Resmi Bapanas",
    x = NULL, y = "Indeks Ketahanan Pangan (IKP 2025)"
  ) +
  tema_akademis +
  theme(legend.position = "none")

p_profil_gabung <- (p_prof1 | p_prof2) + plot_layout(widths = c(1.65, 1))
ggsave(file.path(dir_grafik, "fig05_profil_klaster_dan_ikp.png"), p_profil_gabung,
       width = 11.2, height = 4.9, dpi = 300, bg = "white")

# --- GRAFIK 6: Uncertainty Quantification (Stabilitas Bootstrap & Wilayah Abu-Abu) ---
urutan_kode <- c("KM_ZScore", "KM_Robust", "GMM_ZScore", "GMM_Robust", "PAM_ZScore", "PAM_Robust")
label_kode  <- c(
  KM_ZScore  = "K-Means (Z-Score)",
  KM_Robust  = "K-Means (Median-MAD)",
  GMM_ZScore = "GMM-EM (Z-Score)",
  GMM_Robust = "GMM-EM (Median-MAD)",
  PAM_ZScore = "K-Medoids (Z-Score)",
  PAM_Robust = "K-Medoids (Median-MAD)"
)

p_uq1 <- tabel_boot_draws |>
  mutate(nama = factor(label_kode[kode_model], levels = label_kode[urutan_kode])) |>
  ggplot(aes(x = ari, y = nama, fill = nama)) +
  geom_boxplot(alpha = 0.75, outlier.size = 1.0, width = 0.58) +
  scale_fill_brewer(palette = "Set2") +
  labs(
    title    = sprintf("A. Distribusi Stabilitas Klaster pada %d Ulangan Bootstrap", B_boot),
    subtitle = "Nilai ARI mendekati 1 berarti hasil klaster sangat stabil saat sampel berubah",
    x        = "Adjusted Rand Index (ARI) terhadap Model Penuh",
    y        = NULL
  ) +
  tema_akademis +
  theme(legend.position = "none")

p_uq2 <- ggplot(tabel_uq_wilayah, aes(x = ikp, y = entropi_gmm,
                                      color = factor(klaster_gmm_robust, levels = 1:3,
                                                     labels = nama_klaster_3))) +
  geom_point(alpha = 0.7, size = 1.9) +
  geom_hline(yintercept = 0.50, linetype = "dashed", color = "#C53030") +
  scale_color_manual(values = palet_klaster) +
  labs(
    title    = "B. Peta Ketidakpastian Wilayah ('Wilayah Abu-Abu')",
    subtitle = "Wilayah dengan entropi minimal 0,50 berada pada atau di atas garis merah.",
    x        = "Skor IKP Resmi 2025",
    y        = "Normalized Entropy GMM (0 = Pasti, 1 = Sangat Ragu)",
    color    = NULL
  ) +
  tema_akademis +
  guides(color = guide_legend(nrow = 2))

p_uq_gabung <- (p_uq1 | p_uq2) + plot_layout(widths = c(1.05, 1.15))
ggsave(file.path(dir_grafik, "fig06_evaluasi_uq_bootstrap_entropi.png"), p_uq_gabung,
       width = 11.8, height = 5.2, dpi = 300, bg = "white")

# --- GRAFIK 7: Hasil Simulasi Monte Carlo Ketahanan terhadap Kontaminasi Pencilan ---
p_mc <- tabel_mc_ringkas |>
  mutate(nama = factor(label_kode[kode_model], levels = label_kode[urutan_kode])) |>
  ggplot(aes(x = kontaminasi_persen, y = mean_ari, color = nama, shape = nama)) +
  geom_ribbon(aes(ymin = pmax(0, mean_ari - 1.96 * mcse_ari),
                  ymax = pmin(1, mean_ari + 1.96 * mcse_ari),
                  fill = nama), alpha = 0.14, color = NA, show.legend = FALSE) +
  geom_line(linewidth = 1.05) +
  geom_point(size = 2.8) +
  scale_x_continuous(breaks = c(0, 2, 5, 10, 15), labels = function(x) paste0(x, "%")) +
  scale_y_continuous(limits = c(0, 1.02)) +
  scale_color_manual(values = c("#E53E3E", "#DD6B20", "#805AD5", "#3182CE", "#38A169", "#0B6E4F")) +
  scale_fill_manual(values  = c("#E53E3E", "#DD6B20", "#805AD5", "#3182CE", "#38A169", "#0B6E4F")) +
  labs(
    title    = "Hasil Simulasi Monte Carlo: Ketahanan Metode Klaster terhadap Gangguan Pencilan",
    subtitle = "Rata-rata ARI pemulihan klaster pada wilayah bersih (60 replikasi per tingkat kontaminasi; pita = 95% interval Monte Carlo)",
    x        = "Persentase Wilayah yang Mengalami Gangguan Nilai Ekstrem (Kontaminasi)",
    y        = "Kemiripan dengan Klaster Asli (ARI Pemulihan)",
    color    = "Kombinasi Metode & Standardisasi",
    shape    = "Kombinasi Metode & Standardisasi"
  ) +
  tema_akademis +
  guides(color = guide_legend(nrow = 2), shape = guide_legend(nrow = 2))

ggsave(file.path(dir_grafik, "fig07_simulasi_montecarlo_robustness.png"), p_mc,
       width = 9.5, height = 5.3, dpi = 300, bg = "white")

# --- GRAFIK 8: Sebaran Regional Gugus Kepulauan & Kesesuaian Prioritas Bapanas 2025 ---
df_reg_plot <- fsva_2025 |>
  mutate(Klaster = factor(semua_model$PAM_Robust$cluster, levels = 1:3, labels = nama_klaster_3)) |>
  dplyr::count(gugus_pulau, Klaster) |>
  group_by(gugus_pulau) |>
  mutate(persen = 100 * n / sum(n)) |>
  ungroup()

p_reg1 <- ggplot(df_reg_plot, aes(x = gugus_pulau, y = n, fill = Klaster)) +
  geom_col(width = 0.66, alpha = 0.92) +
  geom_text(aes(label = ifelse(n >= 5, n, "")),
            position = position_stack(vjust = 0.5),
            color = "white", fontface = "bold", size = 3.1) +
  scale_fill_manual(values = palet_klaster) +
  labs(
    title    = "A. Sebaran Klaster per Gugus Kepulauan (FSVA 2025)",
    subtitle = "Jumlah kabupaten/kota pada 7 kawasan kepulauan Indonesia",
    x        = NULL,
    y        = "Jumlah Kabupaten/Kota",
    fill     = NULL
  ) +
  tema_akademis +
  theme(axis.text.x = element_text(angle = 25, hjust = 1))

df_prio_plot <- fsva_2025 |>
  mutate(
    Klaster   = factor(semua_model$PAM_Robust$cluster, levels = 1:3, labels = nama_klaster_3),
    Prioritas = factor(paste0("Prioritas ", prioritas_komposit),
                       levels = paste0("Prioritas ", 1:6))
  ) |>
  dplyr::count(Prioritas, Klaster)

p_reg2 <- ggplot(df_prio_plot, aes(x = Prioritas, y = n, fill = Klaster)) +
  geom_col(width = 0.64, alpha = 0.92) +
  geom_text(aes(label = ifelse(n >= 5, n, "")),
            position = position_stack(vjust = 0.5),
            color = "white", fontface = "bold", size = 3.1) +
  scale_fill_manual(values = palet_klaster) +
  labs(
    title    = "B. Kesesuaian dengan Prioritas Resmi Bapanas (1-6)",
    subtitle = "Prioritas 5-6 terbelah tajam menjadi Agraris (K2) vs Perkotaan (K3)",
    x        = NULL,
    y        = "Jumlah Kabupaten/Kota",
    fill     = NULL
  ) +
  tema_akademis +
  theme(axis.text.x = element_text(angle = 25, hjust = 1))

p_reg_gabung <- (p_reg1 | p_reg2) +
  plot_layout(guides = "collect", widths = c(1.15, 1.0)) &
  theme(legend.position = "bottom")

ggsave(file.path(dir_grafik, "fig08_sebaran_regional_klaster_2025.png"), p_reg_gabung,
       width = 11.6, height = 5.1, dpi = 300, bg = "white")

# Menyimpan catatan sesi R untuk dokumentasi reproduksibilitas
writeLines(capture.output(sessionInfo()), file.path(dir_proyek, "Source Code", "session_info.txt"))

cat("\n==============================================================================\n")
cat("SELURUH TAHAPAN ANALISIS SELESAI TANPA ERROR!\n")
cat("Tabel CSV tersimpan di :", dir_tabel, "\n")
cat("Grafik PNG tersimpan di:", dir_grafik, "\n")
cat("==============================================================================\n")
