<div align="center">

<p>
  <strong>🇹🇷 Türkçe</strong> &nbsp;|&nbsp; <a href="README.en.md">🇬🇧 English</a>
</p>

<br />

<img src="assets/InvestIslandLogo.png" alt="InvestIsland Logo" width="112" height="112" />

# InvestIsland

**macOS Dinamik Ada & Windows Görev Çubuğu için canlı borsa, kripto, döviz/emtia, haber ve portföy takip uygulaması.**

<p>
  <img src="https://img.shields.io/badge/macOS-14%2B-1D1D1F?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Windows-10%20%2F%2011-0078D4?style=flat-square&logo=windows11&logoColor=white" alt="Windows 10/11" />
  <img src="https://img.shields.io/badge/macOS-SwiftUI%20%2B%20AppKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Windows-.NET%208%20WPF-512BD4?style=flat-square&logo=dotnet&logoColor=white" alt=".NET 8 WPF" />
  <img src="https://img.shields.io/badge/Dil-T%C3%BCrk%C3%A7e%20%2F%20English-188C4B?style=flat-square" alt="Turkish & English" />
</p>

<p>
  <a href="https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Installer.dmg">
    <img src="https://img.shields.io/badge/macOS%20%C4%B0ndir-(.dmg)-1D1D1F?style=for-the-badge&logo=apple&logoColor=white" alt="InvestIsland macOS DMG İndir" />
  </a>
  &nbsp;
  <a href="https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Setup.exe">
    <img src="https://img.shields.io/badge/Windows%20%C4%B0ndir-(.exe)-0078D4?style=for-the-badge&logo=windows11&logoColor=white" alt="InvestIsland Windows Setup İndir" />
  </a>
</p>

<br />

<img src="docs/hero-marquee.svg" alt="InvestIsland Kayan Takip Listesi Animasyonu" width="100%" />

</div>

---

## Dinamik Ada Modları

İlk açılışta açılan **Kurulum Sihirbazı** (veya menü çubuğundan `⌘M`) ile Dinamik Ada'da ne görmek istediğini tek tıkla seçebilir, uygulama dilini (**Türkçe / English**) ve çentiğin uzunluğunu (`-40 pt` – `+220 pt`) canlı önizlemeyle ayarlayabilirsin.

<div align="center">
  <img src="docs/modes-preview.svg" alt="InvestIsland Mod Önizlemeleri" width="100%" />
</div>

- **Portföy Takip Modu:** `TRY`, `USD` ve `EUR` pozisyonlarını canlı kurdan birleştirir; toplam portföy değerini, günlük K/Z ve toplam K/Z yüzdesini gösterir. Kurulum sihirbazında seçildiğinde doğrudan portföyünü oluşturmanı ister.
- **Takip Listesi Modu:** Kendi takip listendeki varlıkları **Kayan Ekran (Çentiğin 2 Tarafında Marquee)**, **Teker Teker (Fade)** veya **Sadece En Yüksek Değişim (Top Mover)** stillerinden biriyle gösterir.
- **Genel Popüler Hisseler Modu:** BIST, ABD, Kripto, Döviz ve Gram Altın öne çıkanlarını aynı 3 akış stiliyle takip eder.
- **Sabitlenen Tek Varlık & Minimal Mod:** Dilersen tek favori hisseni sabitle, dilersen tamamen sade kapalı bırakıp yalnızca imleç gelince açılmasını sağla.

---

## Arayüz & Canlı Bildirimler

İmleç çentiğin üzerine geldiğinde (veya tıkladığında) Dinamik Ada akıcı yay animasyonuyla genişler; aktif uygulamanın odağını çalmaz ve başka bir **tam ekran (Fullscreen)** uygulama açıkken bile koyu görünümünü ve konumunu korur.

<div align="center">
  <img src="docs/ui-showcase.png" alt="InvestIsland Genişletilmiş Dinamik Ada ve Canlı Bildirimler" width="100%" />
</div>

---

## Desteklenen Piyasalar, Veri & Haber Kaynakları

### Piyasalar

| Kategori | Örnek Semboller | Öne Çıkan Özellikler |
| :--- | :--- | :--- |
| **BIST** | `THYAO.IS`, `ASELS.IS`, `GARAN.IS`, `XU100.IS` | Arayüzde temiz sembol görünümü (`THYAO`, `BIST100`) |
| **ABD Borsaları** | `AAPL`, `NVDA`, `MSFT`, `TSLA`, `^GSPC`, `^IXIC` | USD fiyat + portföyde otomatik TRY karşılığı |
| **Kripto Paralar** | `BTC-USD`, `ETH-USD`, `SOL-USD`, `XRP-USD` | 7/24 canlı fiyat ve sparkline akışı |
| **Döviz & Emtia** | `USDTRY=X`, `EURTRY=X`, `GC=F`, `GRAM-ALTIN` | **Gram Altın (TL)** otomatik hesaplanır (`Ons × USD/TRY ÷ 31.1035`) |

### Veri Kaynakları (Gecikmeli Ücretsiz veya Gecikmesiz API)

| Sağlayıcı | API Key | Veri Hızı | Açıklama |
| :--- | :---: | :---: | :--- |
| **Yahoo Finance** *(Varsayılan)* | Gerekmez | ~15 dk gecikmeli | Ücretsiz başlangıç, tüm piyasalar destekli |
| **Twelve Data** | Gerekli | Gerçek zamanlı | BIST (`:BIST`), ABD, Döviz & Kripto canlı veri |
| **Finnhub** | Gerekli | Gerçek zamanlı | ABD hisseleri & Kripto canlı veri |
| **Alpha Vantage** | Gerekli | Canlı | Küresel hisse verileri (desteklenmeyenlerde otomatik yedek) |

> **Şeffaflık:** Ücretsiz varsayılan kaynak kullanıldığında arayüzde verilerin ~15 dk gecikmeli olabileceği açıkça belirtilir; ayarlardan kendi API anahtarını ekleyip tek tıkla doğrulayarak gecikmesiz verilere geçebilirsin.

### Seçilebilir Haber Kaynakları

Önemli piyasa haberleri Dinamik Ada'da canlı bildirim olarak açılır (isteğe bağlı açılıp kapatılabilir):

- **BloombergHT** — Türkçe BIST, TCMB, döviz & ekonomi son dakika
- **Investing.com TR** — Türkçe borsa, hisse, altın & küresel piyasalar
- **Yahoo Finance** — Takip ettiğin sembollere özel küresel akış
- **CNBC Finance** — ABD borsaları, Fed ve Wall Street akışı
- **CoinDesk** — Bitcoin ve kripto para gelişmeleri

---

## Kurulum

### 1. Hazır Kurulum Dosyaları (Önerilen)

- **macOS:** 👉 [InvestIsland-Installer.dmg İndir](https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Installer.dmg) *(açıp `Applications` klasörüne sürükle)*
- **Windows 10 / 11:** 👉 [InvestIsland-Setup.exe İndir](https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Setup.exe) *(görev çubuğunda sağ, sol veya üst ortada çalışır)*
- Tüm sürümler & taşınabilir sürümler: [GitHub Releases](https://github.com/Enevolex/InvestIsland/releases/latest) & [GitHub Actions](https://github.com/Enevolex/InvestIsland/actions)

### 2. Kaynak Koddan Derleme

**macOS (macOS 14+ & Swift 6):**
```bash
./scripts/build_app.sh
./scripts/build_dmg.sh
open "dist/InvestIsland.app"
```

**Windows (Windows 10/11 & .NET 8 SDK):**
```powershell
dotnet test windows\InvestIsland.Core.Tests\InvestIsland.Core.Tests.csproj
dotnet publish windows\InvestIsland.App\InvestIsland.App.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o dist\win-x64
```

---

## Proje Yapısı

```text
├── assets/          # Uygulama logosu, AppIcon.icns, AppIcon.ico ve DMG kurulum tasarımı
├── docs/            # README animasyonlu SVG ve arayüz önizlemeleri
├── macos/           # Native macOS uygulaması (SwiftUI + AppKit · TR/EN)
├── windows/         # Native Windows Görev Çubuğu uygulaması (.NET 8 WPF + Win32 · TR/EN)
│   ├── InvestIsland.Core/         # Saf C# veri modelleri, API, RSS, portföy & alarm motoru
│   ├── InvestIsland.App/          # Taskbar Dynamic Island penceresi, Sistem Tepsisi & Sihirbaz
│   ├── InvestIsland.Core.Tests/   # xUnit çekirdek test paketi
│   └── installer/                 # Inno Setup (InvestIsland-Setup.exe) betiği
├── shared/          # Mac & Windows ortak JSON şemaları ve popüler semboller
└── .github/workflows/             # Otomatik Windows derleme & kurulum paketi CI/CD
```

Kullanıcı verileri macOS'ta `~/Library/Application Support/InvestIsland/`, Windows'ta `%APPDATA%\InvestIsland\` altında aynı standart JSON formatında saklanır.
