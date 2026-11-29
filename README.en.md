<div align="center">

<p>
  <a href="README.md">🇹🇷 Türkçe</a> &nbsp;|&nbsp; <strong>🇬🇧 English</strong>
</p>

<br />

<img src="assets/InvestIslandLogo.png" alt="InvestIsland Logo" width="112" height="112" />

# InvestIsland

**Native macOS Dynamic Island tracker for stocks, crypto, FX/commodities, breaking market news, and multi-currency portfolios.**

<p>
  <img src="https://img.shields.io/badge/macOS-14%2B-1D1D1F?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-0A84FF?style=flat-square" alt="SwiftUI + AppKit" />
  <img src="https://img.shields.io/badge/Language-English%20%2F%20T%C3%BCrk%C3%A7e-188C4B?style=flat-square" alt="English & Turkish" />
</p>

<p>
  <a href="https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Installer.dmg">
    <img src="https://img.shields.io/badge/Download%20for%20macOS-(.dmg)-1D1D1F?style=for-the-badge&logo=apple&logoColor=white" alt="Download InvestIsland DMG" />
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

### 1. Direct DMG Installer (Recommended)

- 👉 **[Download InvestIsland-Installer.dmg (Latest Release)](https://github.com/Enevolex/InvestIsland/releases/latest/download/InvestIsland-Installer.dmg)**
- All releases: [GitHub Releases](https://github.com/Enevolex/InvestIsland/releases/latest)

Open the `.dmg` file and drag **InvestIsland** into your `Applications` folder.

### 2. Build from Source

Requirements: **macOS 14+** and **Swift 6** (Xcode or Apple Command Line Tools).

```bash
# Build release binary and create dist/InvestIsland.app
./scripts/build_app.sh

# Build Apple-minimalist dist/InvestIsland-Installer.dmg
./scripts/build_dmg.sh

# Launch the app
open "dist/InvestIsland.app"
```

### Run Core Tests

```bash
swift run --package-path macos BorsaIslandSelfTest
```

---

## Project Structure & Windows Roadmap

```text
├── assets/          # App logo, AppIcon.icns, and DMG installer artwork
├── docs/            # Animated SVG previews and UI showcase assets
├── macos/           # Native macOS app (SwiftUI + AppKit · EN/TR)
│   └── Sources/
│       ├── BorsaIslandCore/       # Pure Swift models, API, RSS, portfolio & alert engines
│       ├── BorsaIsland/           # Dynamic Island NSPanel, SwiftUI views & Setup Wizard
│       └── BorsaIslandSelfTest/   # 48-assertion core test suite
├── shared/          # Cross-platform JSON schemas & symbol catalog for future Windows client
└── scripts/         # .app and .dmg packaging scripts
```

User data is persisted in standard JSON files (`portfolio.json`, `watchlist.json`, `alerts.json`, `settings.json`) under `~/Library/Application Support/InvestIsland/`, ready to share with the upcoming **Windows** client.
