# =============================================================================
#  İST 4202 Aktüerya ve Risk Yönetimi — Dönem Projesi
#  Otomobil Sigortasında Toplam Hasar Modeli ve GLM Uygulaması
#
#  Dokuz Eylül Üniversitesi — İstatistik Bölümü
#
#  Bu betik proje kök dizininden çalıştırılmalıdır:
#      Rscript R/aktuerya_analizi.R
# =============================================================================


# -----------------------------------------------------------------------------
# 0. Kütüphaneler ve Veri
# -----------------------------------------------------------------------------
suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
})

dir.create("figures", showWarnings = FALSE)

claims <- read.table("data/claimsdata2024.txt", header = TRUE)
auto   <- read.csv2("data/autodata.txt", header = TRUE)


# -----------------------------------------------------------------------------
# 1. Bölüm A — Keşifsel Veri Analizi (EDA)
# -----------------------------------------------------------------------------

# 1.1 Cost değişkeninin dağılımı (sıfır / negatif / pozitif kayıtlar)
cat("\n--- Claims Verisi: Cost Dağılımı ---\n")
cost_dagilimi <- claims %>%
  summarise(
    sifir_kayitlar   = sum(cost == 0),
    negatif_kayitlar = sum(cost <  0),
    pozitif_kayitlar = sum(cost >  0)
  )
print(cost_dagilimi)

# 1.2 Teminat (coverage) frekansı ve ortalama hasar
cat("\n--- Teminat Bazında Frekans ve Ortalama Hasar ---\n")
coverage_analizi <- claims %>%
  group_by(coverage) %>%
  summarise(
    frekans        = n(),
    ortalama_hasar = mean(cost)
  ) %>%
  arrange(desc(frekans))
print(coverage_analizi)

# 1.3 Aynı poliçeye ait birden fazla kayıt kontrolü
policeler_coklu <- claims %>%
  count(ncontract) %>%
  filter(n > 1)
cat("\nBirden fazla kaydı olan poliçe sayısı:", nrow(policeler_coklu), "\n")

# 1.4 Merge öncesi kayıt sayıları
cat("\n--- Merge Öncesi Kayıt Sayıları ---\n")
cat("Auto verisi (poliçe sayısı)         :", nrow(auto), "\n")
cat("Claims verisi (ham kayıt sayısı)    :", nrow(claims), "\n")
cat("Claims verisi (tekil poliçe sayısı) :", n_distinct(claims$ncontract), "\n")
cat("Ortak poliçe sayısı                 :",
    length(intersect(auto$ncontract, claims$ncontract)), "\n")

# 1.5 Grafikler
pozitif_hasarlar <- claims %>% filter(cost > 0)

g_teminat <- ggplot(claims, aes(x = coverage, fill = coverage)) +
  geom_bar() +
  theme_minimal() +
  labs(title = "Teminat (Coverage) Türlerine Göre Kayıt Sayıları",
       x = "Teminat Türü", y = "Frekans")

g_histogram <- ggplot(pozitif_hasarlar, aes(x = cost)) +
  geom_histogram(bins = 50, fill = "steelblue", color = "black", alpha = 0.7) +
  scale_x_log10() +
  theme_minimal() +
  labs(title = "Pozitif Hasar Tutarlarının Dağılımı (Log Eksen)",
       x = "Hasar Tutarı (Log10)", y = "Frekans")

g_boxplot <- ggplot(pozitif_hasarlar, aes(y = cost)) +
  geom_boxplot(fill = "tomato", alpha = 0.7) +
  scale_y_log10() +
  theme_minimal() +
  labs(title = "Pozitif Hasar Tutarları — Boxplot (Uç Değer Görünümü)",
       y = "Hasar Tutarı (Log10)")

ggsave("figures/01_teminat_dagilimi.png",    g_teminat,   width = 9, height = 7.5, dpi = 110)
ggsave("figures/02_hasar_histogram_log.png", g_histogram, width = 9, height = 7.5, dpi = 110)
ggsave("figures/03_hasar_boxplot_log.png",   g_boxplot,   width = 9, height = 7.5, dpi = 110)


# -----------------------------------------------------------------------------
# 2. Bölüm B — Veri Hazırlama ve Toplulaştırma (Aggregation)
# -----------------------------------------------------------------------------

# Poliçe bazında hasar özetleri
claims_agg <- claims %>%
  group_by(ncontract) %>%
  summarise(
    claim_count    = sum(cost > 0),
    has_claim      = any(cost > 0),
    total_cost_net = sum(cost),
    total_cost_pos = sum(ifelse(cost > 0, cost, 0))
  )

# Ana portföy (autodata) ile birleştirme — hasarsız poliçeler 0 ile doldurulur
data_final <- auto %>%
  left_join(claims_agg, by = "ncontract") %>%
  mutate(
    claim_count    = ifelse(is.na(claim_count),    0, claim_count),
    has_claim      = ifelse(is.na(has_claim),      0, has_claim),
    total_cost_net = ifelse(is.na(total_cost_net), 0, total_cost_net),
    total_cost_pos = ifelse(is.na(total_cost_pos), 0, total_cost_pos)
  )

# Kategorik değişkenleri faktöre dönüştürme
data_final <- data_final %>%
  mutate(across(c(zone, power, bonus, brand, fuel, popdensity, region), as.factor))

cat("\n--- Merge Sonrası Kayıt Sayıları ---\n")
cat("data_final satır sayısı :", nrow(data_final), "\n")
cat("Hasarlı poliçe sayısı   :", sum(data_final$has_claim), "\n")
cat("Hasarsız poliçe sayısı  :", sum(data_final$has_claim == 0), "\n")


# -----------------------------------------------------------------------------
# 3. Bölüm C — Aggregate (Toplam) Hasar Modeli
# -----------------------------------------------------------------------------

# Tip dönüşümü: exposition içindeki olası virgülleri noktaya çevirip sayısala zorla
data_final$exposition <- as.numeric(gsub(",", ".", data_final$exposition))

# Modelleme öncesi güvenlik kontrolleri
data_final <- data_final %>%
  filter(exposition > 0) %>%                                      # log(0) = -Inf hatasını önle
  mutate(agevehicle = ifelse(is.na(agevehicle), 0, agevehicle))  # yeni araç NA'larını doldur

toplam_exposure <- sum(data_final$exposition, na.rm = TRUE)
hasarli_oran    <- mean(data_final$has_claim) * 100

# Frekans (λ): toplam hasar adedi / toplam maruziyet
lambda <- sum(data_final$claim_count) / toplam_exposure

# Şiddet E[X]: hasar başına ortalama tutar (hasar adedi bazında)
e_x <- sum(data_final$total_cost_pos) / sum(data_final$claim_count)

# Beklenen toplam hasar: E[S] = λ · E[X] · Exposure
toplam_hasar_beklentisi <- lambda * e_x * toplam_exposure

cat("\n--- Aggregate Model Sonuçları ---\n")
cat("Toplam exposure         :", round(toplam_exposure, 2), "\n")
cat("Hasarlı poliçe oranı    : %", round(hasarli_oran, 2), "\n")
cat("Frekans (lambda)        :", round(lambda, 4), "\n")
cat("Şiddet E[X]             :", round(e_x, 1), "\n")
cat("Beklenen toplam hasar   :", round(toplam_hasar_beklentisi / 1e6, 2), "milyon\n")


# -----------------------------------------------------------------------------
# 4. Bölüm D — GLM Modelleri
# -----------------------------------------------------------------------------

# bonus değişkeni sürekli (numeric) olarak modele girer
data_final$bonus <- as.numeric(as.character(data_final$bonus))

aciklayicilar <- "zone + power + agevehicle + agedriver + bonus + brand + fuel + popdensity + region"

# 4.1 Frekans Modeli — Poisson GLM (log link, offset = log(exposition))
#     Soru: Bu poliçede kaç hasar beklenir?
frekans_modeli <- glm(
  as.formula(paste("claim_count ~", aciklayicilar, "+ offset(log(exposition))")),
  data   = data_final,
  family = poisson(link = "log")
)
cat("\n--- Frekans Modeli (Poisson GLM) ---\n")
print(summary(frekans_modeli))

# 4.2 Şiddet Modeli — Gamma GLM (log link), yalnızca hasarlı poliçeler
#     Soru: Bir hasar oluştuğunda ortalama ne kadar maliyet beklenir?
#     Yanıt değişkeni HASAR BAŞINA ortalama tutardır (toplam tutar / hasar adedi).
#     Birden fazla hasarı olan poliçelerin ortalaması daha güvenilir olduğundan
#     hasar adedi ağırlık (weights) olarak verilir.
hasarli_policeler <- data_final %>%
  filter(total_cost_pos > 0) %>%
  mutate(ort_hasar = total_cost_pos / claim_count)

siddet_modeli <- glm(
  as.formula(paste("ort_hasar ~", aciklayicilar)),
  data    = hasarli_policeler,
  weights = claim_count,
  family  = Gamma(link = "log")
)
cat("\n--- Şiddet Modeli (Gamma GLM) ---\n")
print(summary(siddet_modeli))

# 4.3 Oluşum Modeli — Lojistik GLM (logit link)
#     Soru: Poliçede en az bir hasar oluşur mu? (0/1)
olusum_modeli <- glm(
  as.formula(paste("has_claim ~", aciklayicilar)),
  data   = data_final,
  family = binomial(link = "logit")
)
cat("\n--- Oluşum Modeli (Lojistik GLM) ---\n")
print(summary(olusum_modeli))


# -----------------------------------------------------------------------------
# 5. Bölüm E — Saf Prim (Pure Premium) ve Karşılaştırma
# -----------------------------------------------------------------------------

# Birim uyumu: Aggregate modeldeki λ·E[X] YILLIK primdir. GLM tarafında da
# yıllık prim elde etmek için frekans tahmini exposition = 1 (1 poliçe-yılı)
# ile yapılır. type = "response" → log ölçeğinden gerçek ölçeğe dönüş.
yillik_veri <- data_final %>% mutate(exposition = 1)

data_final$beklenen_frekans <- predict(frekans_modeli, newdata = yillik_veri, type = "response")
data_final$beklenen_siddet  <- predict(siddet_modeli,  newdata = data_final,  type = "response")

# Yıllık Pure Premium = Yıllık Beklenen Frekans × Hasar Başına Beklenen Şiddet
data_final$pure_premium <- data_final$beklenen_frekans * data_final$beklenen_siddet

cat("\n--- Yıllık Pure Premium İstatistikleri (GLM) ---\n")
print(summary(data_final$pure_premium))

# Karşılaştırma: λ·E[X] maruziyet ağırlıklı bir ortalama olduğundan
# GLM primlerinin de maruziyet ağırlıklı ortalaması alınır.
glm_ort_prim     <- weighted.mean(data_final$pure_premium, data_final$exposition)
glm_toplam_hasar <- sum(data_final$pure_premium * data_final$exposition)

cat("\nAggregate model yıllık pure premium (λ·E[X])        :", round(lambda * e_x, 2), "\n")
cat("GLM yıllık pure premium (maruziyet ağırlıklı ort.)  :", round(glm_ort_prim, 2), "\n")
cat("Aggregate model beklenen toplam hasar (milyon)      :", round(toplam_hasar_beklentisi / 1e6, 2), "\n")
cat("GLM beklenen toplam hasar (milyon)                  :", round(glm_toplam_hasar / 1e6, 2), "\n")
cat("Gerçekleşen toplam pozitif hasar (milyon)           :", round(sum(data_final$total_cost_pos) / 1e6, 2), "\n")
