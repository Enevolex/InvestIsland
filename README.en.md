<div align="center">

<p>
  <a href="README.md">🇹🇷 Türkçe</a> &nbsp;|&nbsp; <strong>🇬🇧 English</strong>
</p>

<br />

<img src="assets/InvestIslandLogo.png" alt="InvestIsland Logo" width="112" height="112" />

# InvestIsland

**Native macOS Dynamic Island & Windows Taskbar tracker for stocks, crypto, FX/commodities, breaking news, and multi-currency portfolios.**

<p>
  <img src="https://img.shields.io/badge/macOS-14%2B-1D1D1F?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Windows-10%20%2F%2011-0078D4?style=flat-square&logo=windows11&logoColor=white" alt="Windows 10/11" />
  <img src="https://img.shields.io/badge/macOS-SwiftUI%20%2B%20AppKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Windows-.NET%208%20WPF-512BD4?style=flat-square&logo=dotnet&logoColor=white" alt=".NET 8 WPF" />
  <img src="https://img.shields.io/badge/Language-English%20%2F%20T%C3%BCrk%C3%A7e-188C4B?style=flat-square" alt="English & Turkish" />
</p>

<p>
  <a href="https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Installer.dmg">
    <img src="https://img.shields.io/badge/Download%20macOS-(.dmg)-1D1D1F?style=for-the-badge&logo=apple&logoColor=white" alt="Download macOS DMG" />
  </a>
  &nbsp;
  <a href="https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Setup.exe">
    <img src="https://img.shields.io/badge/Download%20Windows-(.exe)-0078D4?style=for-the-badge&logo=windows11&logoColor=white" alt="Download Windows Setup" />
  </a>
</p>

<br />

<img src="docs/hero-marquee-en.svg" alt="InvestIsland Dual-Wing Marquee Animation" width="100%" />

</div>

---

## Dynamic Island Modes

Choose exactly what you want to see via the built-in **Setup Wizard** on first launch (or anytime via `⌘M`), switch language live (**English / Türkçe**), and customize the island width (`-40 pt` to `+220 pt`) with instant preview.

<div align="center">
  <img src="docs/modes-preview-en.svg" alt="InvestIsland Dynamic Island Modes" width="100%" />
</div>

- **Portfolio Mode:** Combines `USD`, `TRY`, and `EUR` positions using live FX rates to show total portfolio value, daily P&L, and total P&L. Selecting this mode in the Setup Wizard prompts you to add your holdings right away.
- **Watchlist Mode:** Displays your tracked assets using **Dual-Wing Marquee (Scrolling Ticker)**, **One-by-One Fade**, or **Top Mover Only**.
- **Popular Markets Mode:** Tracks trending US stocks, BIST equities, crypto, gold & FX with the same 3 animated flow styles.
- **Pinned Asset & Minimal Mode:** Pin a single favorite ticker or keep the notch ultra-minimal until hovered.

---

## Interface & Live Alerts

Hover or click the island to expand smoothly with spring physics — it never steals focus from your active app and stays crisp, pure black, and visible even over **Fullscreen** apps and Spaces.

<div align="center">
  <img src="docs/ui-showcase.png" alt="InvestIsland Expanded Dynamic Island and Live Alerts" width="100%" />
</div>

---

## Supported Markets, Data & News Sources

### Markets

| Category | Example Symbols | Highlights |
| :--- | :--- | :--- |
| **US Equities** | `AAPL`, `NVDA`, `MSFT`, `TSLA`, `^GSPC`, `^IXIC` | Live USD quotes + automatic multi-currency portfolio conversion |
| **BIST (Istanbul)** | `THYAO.IS`, `ASELS.IS`, `GARAN.IS`, `XU100.IS` | Clean ticker display (`THYAO`, `BIST100`) |
| **Crypto** | `BTC-USD`, `ETH-USD`, `SOL-USD`, `XRP-USD` | 24/7 quotes & intraday sparklines |
| **FX & Commodities** | `USDTRY=X`, `EURTRY=X`, `GC=F`, `GRAM-ALTIN` | Automatic **Gram Gold (TRY)** synthesis (`Ounce × USD/TRY ÷ 31.1035`) |

### Market Data Providers (Free Delayed or Real-Time API Key)

| Provider | API Key | Latency | Notes |
| :--- | :---: | :---: | :--- |
| **Yahoo Finance** *(Default)* | None | ~15m delayed | Works out of the box across all markets |
| **Twelve Data** | Required | Real-time | Real-time US, BIST (`:BIST`), FX & Crypto |
| **Finnhub** | Required | Real-time | Real-time US equities & Crypto |
| **Alpha Vantage** | Required | Live | Global equities (automatic fallback for unsupported symbols) |

> **Transparency:** When using the free default source, InvestIsland clearly displays a `~15m Delayed` indicator. You can paste and verify your own API key in Settings at any time for real-time quotes.

### Selectable News Sources

Breaking market headlines expand into a sleek Dynamic Island banner (toggleable per user preference):

- **Yahoo Finance** — Symbol-specific global market headlines
- **CNBC Finance** — US markets, Fed & Wall Street RSS feed
- **CoinDesk** — Bitcoin, Ethereum & crypto market news
- **BloombergHT** — Turkish economy, BIST & central bank headlines
- **Investing.com TR** — Equities, gold, FX & global markets

---

## Installation

### 1. Direct Installers (Recommended)

- **macOS:** 👉 [Download InvestIsland-Installer.dmg](https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Installer.dmg) *(open & drag into `Applications`)*
- **Windows 10 / 11:** 👉 [Download InvestIsland-Setup.exe](https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Setup.exe) *(docks seamlessly on Taskbar Right, Left, or Top Center)*
- All releases & portable builds: [GitHub Releases](https://github.com/Enevolex/InvestIsland/releases/latest) & [GitHub Actions](https://github.com/Enevolex/InvestIsland/actions)

### 2. Build from Source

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

## Project Structure

```text
├── assets/          # App logo, AppIcon.icns, AppIcon.ico, and DMG artwork
├── docs/            # Animated SVG previews and UI showcase assets
├── macos/           # Native macOS app (SwiftUI + AppKit · EN/TR)
├── windows/         # Native Windows Taskbar app (.NET 8 WPF + Win32 · EN/TR)
│   ├── InvestIsland.Core/         # Pure C# models, API, RSS, portfolio & alert engines
│   ├── InvestIsland.App/          # Taskbar Dynamic Island window, System Tray & Setup Wizard
│   ├── InvestIsland.Core.Tests/   # xUnit core test suite
│   └── installer/                 # Inno Setup script (InvestIsland-Setup.exe)
├── shared/          # Shared JSON schemas & symbol catalog across macOS & Windows
└── .github/workflows/             # Automated Windows build & installer CI/CD
```

User data is persisted in standard JSON files under `~/Library/Application Support/InvestIsland/` on macOS and `%APPDATA%\InvestIsland\` on Windows.
