<div align="center">

# 🚗 Otomobil Sigortasında Toplam Hasar Modeli ve GLM ile Fiyatlandırma

**Auto Insurance Claims Modelling & GLM-Based Pricing in R**

[![R](https://img.shields.io/badge/R-4.x-276DC3?logo=r&logoColor=white)](https://www.r-project.org/)
[![dplyr](https://img.shields.io/badge/dplyr-data%20wrangling-1f77b4)](https://dplyr.tidyverse.org/)
[![ggplot2](https://img.shields.io/badge/ggplot2-visualization-e377c2)](https://ggplot2.tidyverse.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

*İST 4202 Aktüerya ve Risk Yönetimi — Dokuz Eylül Üniversitesi, Bilgisayar Bilimleri Bölümü*

</div>

---

## 📌 Proje Özeti

Bu projede 50.000 poliçelik bir otomobil sigortası portföyü ve 7.569 hasar kaydı kullanılarak:

1. Portföy genelinde **Aggregate (Toplam) Hasar Modeli** — frekans × şiddet yaklaşımı ile beklenen toplam hasar,
2. Poliçe özelliklerine göre riski kişiselleştiren **Genelleştirilmiş Doğrusal Modeller (GLM)**:
   - **Frekans** → Poisson GLM, `offset(log(exposure))`
   - **Şiddet** → Gamma GLM, log link
   - **Hasar oluşumu** → Lojistik (Binomial) GLM
3. Her poliçe için **saf prim (pure premium)** tahmini ve homojen tarife ile karşılaştırma

yapılmıştır. Sonuç olarak GLM yaklaşımının, çapraz sübvansiyonu önleyen ve yorumlanabilir bir tarifelendirme sağladığı gösterilmiştir.

## 🗂️ Proje Yapısı

```
├── R/
│   └── aktuerya_analizi.R      # Tüm analiz: EDA → veri hazırlama → aggregate model → GLM → pure premium
├── data/
│   ├── autodata.txt            # Poliçe & araç özellikleri (50.000 poliçe)
│   └── claimsdata2024.txt      # Hasar kayıtları (7.569 kayıt)
├── figures/                    # Betik tarafından üretilen grafikler
├── report/
│   └── IST4202_Grup15_Rapor.pdf
└── README.md
```

## 📊 Veri Seti

| Dosya | Kayıt | Açıklama |
|---|---|---|
| `autodata.txt` | 50.000 | `ncontract`, `exposition`, `zone`, `power`, `agevehicle`, `agedriver`, `bonus`, `brand`, `fuel`, `popdensity`, `region` |
| `claimsdata2024.txt` | 7.569 | `ncontract`, `coverage` (teminat türü), `cost` (hasar tutarı) |

## 🔬 Metodoloji

```mermaid
flowchart LR
    A["Ham Veri<br/>autodata + claims"] --> B["EDA<br/>dağılımlar, uç değerler"]
    B --> C["Poliçe bazında<br/>aggregation + left join"]
    C --> D["Aggregate Model<br/>E[S] = λ · E[X] · Exposure"]
    C --> E["GLM'ler<br/>Poisson · Gamma · Logit"]
    E --> F["Pure Premium<br/>E[N] × E[X]"]
    D --> G["Karşılaştırma"]
    F --> G
```

**Aggregate model:**

$$
\lambda = \frac{\sum N_i}{\sum e_i}, \qquad
E[X] = \frac{\sum X_i}{\sum N_i}, \qquad
E[S] = \lambda \cdot E[X] \cdot \sum e_i
$$

**GLM tabanlı yıllık saf prim:**

$$
\text{Pure Premium}_i = \underbrace{E[N_i \mid \mathbf{x}_i,\, e_i = 1]}_{\text{Poisson GLM}} \times \underbrace{E[X_i \mid \mathbf{x}_i]}_{\text{Gamma GLM (ağırlıklı)}}
$$

## 📈 Temel Sonuçlar

| Gösterge | Değer |
|---|---|
| Toplam maruziyet (exposure) | **26.431,13** poliçe-yıl |
| Hasarlı poliçe oranı | **%9,93** |
| Hasar frekansı (λ) | **0,2344** |
| Ortalama hasar şiddeti E[X] | **2.220,4** |
| Gerçekleşen / Aggregate beklenen toplam hasar | **13,76 milyon** |
| GLM beklenen toplam hasar | **13,92 milyon** |
| Aggregate model yıllık saf primi (λ·E[X]) | **520,51** |
| GLM yıllık saf primi (maruziyet ağırlıklı ort. / medyan) | **526,61** / **476,35** |

> **Not:** Ders tesliminden sonra kod gözden geçirilerek şiddet modeli hasar başına ortalama maliyet (`total_cost_pos / claim_count`, `weights = claim_count`) üzerinden kurulmuş ve GLM prim tahminleri yıllık bazda (`exposition = 1`) hesaplanmıştır. 📄 [PDF rapor](report/IST4202_Grup15_Rapor.pdf) orijinal teslim halindedir.

**GLM bulgularından öne çıkanlar:**
- 🚙 **Araç yaşı (`agevehicle`)** hem hasar frekansını hem de şiddetini istatistiksel olarak anlamlı biçimde **azaltır** (p < 0,001).
- 📍 **Bölge (`region`)** seviyeleri yükseldikçe hasar frekansı ve hasar olasılığı belirgin şekilde **artar**.
- ⛽ **Yakıt tipi E (`fuelE`)** düşük hasar frekansı ile ilişkilidir.
- 🎯 **Bonus-malus (`bonus`)** katsayısı tüm modellerde pozitif ve anlamlıdır.

### Keşifsel Veri Analizi

<p align="center">
  <img src="figures/01_teminat_dagilimi.png" width="32%" alt="Teminat dağılımı"/>
  <img src="figures/02_hasar_histogram_log.png" width="32%" alt="Hasar histogramı"/>
  <img src="figures/03_hasar_boxplot_log.png" width="32%" alt="Hasar boxplot"/>
</p>

Hasar tutarları sigorta verilerine özgü **aşırı sağa çarpık** bir yapı gösterir (log ölçekte mod ≈ 1.000); bu nedenle şiddet modeli için Gamma dağılımı tercih edilmiştir.

## ▶️ Çalıştırma

```r
install.packages(c("dplyr", "ggplot2"))
```

```bash
git clone https://github.com/erenonder35/auto-insurance-glm-pricing.git
cd auto-insurance-glm-pricing
Rscript R/aktuerya_analizi.R
```

> Betik proje kök dizininden çalıştırılmalıdır. RStudio kullanıyorsanız `Aktuerya_Proje.Rproj` dosyasını açmanız yeterlidir.

Detaylı yorumlar ve model çıktıları için 📄 [proje raporuna](report/IST4202_Grup15_Rapor.pdf) bakabilirsiniz.

## 👥 Proje Ekibi

- **Eren Önder**
- Harun Yardımcı
- Yaman Arıcı
- Furkan Aydın
- Emre Barış Borak

---

<details>
<summary>🇬🇧 <b>English Summary</b></summary>

<br/>

This project models an auto insurance portfolio (50,000 policies, 7,569 claim records) in **R**:

- **Exploratory analysis** of claim costs (heavy right skew, outliers) and coverage types
- **Collective risk (aggregate) model:** claim frequency λ = 0.2344, mean severity E[X] = 2,220.4, expected aggregate loss ≈ 13.76M
- **GLMs for risk-based pricing:** Poisson frequency model with log-exposure offset, Gamma severity model (log link), and a logistic claim-occurrence model
- **Pure premium** per policy (expected frequency × expected severity), compared against the flat aggregate premium (520.51)

GLM-based pricing captures heterogeneity across vehicle age, region, fuel type and bonus-malus class, avoiding the cross-subsidisation inherent in a flat tariff.

</details>
