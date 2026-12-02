import AppKit
import BorsaIslandCore
import SwiftUI

public struct SetupWizardView: View {
    @ObservedObject var appState: AppState
    let onFinish: () -> Void

    // Inline Portfolio Builder state (shown when Portfolio mode is selected)
    @State private var posSymbol: String = "THYAO.IS"
    @State private var posDisplay: String = "THYAO"
    @State private var posName: String = "Türk Hava Yolları"
    @State private var posCategory: MarketCategory = .bist
    @State private var posCurrency: AssetCurrency = .try
    @State private var posQuantity: String = ""
    @State private var posCost: String = ""

    // API Test state
    @State private var apiTestMessage: String? = nil
    @State private var apiTestSuccess: Bool = false
    @State private var isTestingAPI: Bool = false

    public init(appState: AppState, onFinish: @escaping () -> Void) {
        self.appState = appState
        self.onFinish = onFinish
    }

    private var hasStep2Section: Bool {
        appState.settings.compactMode == .portfolioSummary || appState.settings.compactMode.usesListFlow
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Hero Header with real InvestIsland logo
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    BrandLogoView(size: 46)
                        .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("InvestIsland Kurulumu")
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                        Text("Dinamik Ada'da ne görmek istediğini, haber kaynaklarını ve veri kaynağını seç.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.top, 18)
            .padding(.horizontal, 24)
            .padding(.bottom, 14)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // 1. Primary Mode Selection
                    sectionHeader(step: "1", title: "Dinamik Ada'da Ne Gösterilsin?")

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(CompactDisplayMode.allCases) { mode in
                            modeCard(mode)
                        }
                    }

                    // 2A. Portfolio Builder (when Portfolio mode is selected)
                    if appState.settings.compactMode == .portfolioSummary {
                        portfolioSetupSection
                    }

                    // 2B. List Transition Style (when Watchlist or Popular Markets is selected)
                    if appState.settings.compactMode.usesListFlow {
                        listFlowSetupSection
                    }

                    // 3. News Sources & Notifications
                    let newsStep = hasStep2Section ? 3 : 2
                    sectionHeader(step: "\(newsStep)", title: "Haber Kaynakları & Bildirimler")

                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: $appState.settings.newsNotificationsEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Önemli piyasa haberleri Dinamik Ada'da bildirim olarak gelsin")
                                    .font(.subheadline.weight(.semibold))
                                Text("Seçtiğin kaynaklardan son dakika ekonomi, borsa ve kripto gelişmeleri")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Haber Kaynaklarını Seç:")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)

                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
                                ForEach(NewsSource.allCases) { source in
                                    newsSourceChip(source)
                                }
                            }
                        }

                        if appState.settings.newsNotificationsEnabled {
                            HStack {
                                Text("Haber Kapsamı:")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Picker("", selection: $appState.settings.newsScope) {
                                    ForEach(NewsScope.allCases) { scope in
                                        Text(scope.title).tag(scope)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 260)
                            }
                        }

                        Divider()

                        Toggle(isOn: Binding(
                            get: { appState.settings.autoMoveAlertPercent > 0 },
                            set: { appState.settings.autoMoveAlertPercent = $0 ? 3.0 : 0.0 }
                        )) {
                            Text("Sert fiyat hareketlerinde otomatik uyarı (±%\(String(format: "%.1f", max(3.0, appState.settings.autoMoveAlertPercent))))")
                                .font(.subheadline.weight(.semibold))
                        }

                        Toggle("Bildirimlerde hafif ses çal", isOn: $appState.settings.alertSoundEnabled)
                            .font(.subheadline)
                    }
                    .padding(14)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    // 4. Market Data Source & Delayed Data Notice + Real-Time API Key
                    sectionHeader(step: "\(newsStep + 1)", title: "Piyasa Verisi & Gecikmesiz API (Opsiyonel)")

                    VStack(alignment: .leading, spacing: 11) {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: appState.isUsingDelayedData ? "clock.badge.exclamationmark.fill" : "bolt.shield.fill")
                                .font(.system(size: 16))
                                .foregroundColor(appState.isUsingDelayedData ? IslandPalette.gold : IslandPalette.positive)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(
                                    appState.isUsingDelayedData
                                        ? "Bilgi: Varsayılan ücretsiz veriler ~15 dk gecikmeli olabilir"
                                        : "Gerçek zamanlı API sağlayıcı seçili: \(appState.settings.dataProvider.shortBadge)"
                                )
                                .font(.subheadline.bold())
                                Text("Ücretsiz Yahoo Finance bağlantısı API anahtarı gerektirmez ancak BIST ve bazı borsalarda 15 dk gecikmeli veri sunar. Gecikmesiz canlı veri için aşağıdan bir API sağlayıcı seçip kendi anahtarını girebilirsin.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(10)
                        .background(
                            (appState.isUsingDelayedData ? IslandPalette.gold : IslandPalette.positive).opacity(0.10),
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                        )

                        Picker("Veri Sağlayıcı", selection: $appState.settings.dataProvider) {
                            ForEach(MarketDataProvider.allCases) { provider in
                                Text(provider.title).tag(provider)
                            }
                        }

                        if appState.settings.dataProvider.requiresAPIKey {
                            HStack(spacing: 8) {
                                SecureField("API Anahtarını (API Key) buraya yapıştır...", text: $appState.settings.apiKey)
                                    .textFieldStyle(.roundedBorder)

                                Button(isTestingAPI ? "Doğrulanıyor..." : "Bağlantıyı Doğrula") {
                                    runAPITest()
                                }
                                .buttonStyle(.bordered)
                                .disabled(isTestingAPI || appState.settings.apiKey.trimmingCharacters(in: .whitespaces).isEmpty)

                                Button("API Key Al") {
                                    if let url = URL(string: appState.settings.dataProvider.apiSignupURL) {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .buttonStyle(.link)
                            }

                            if let msg = apiTestMessage {
                                Text(msg)
                                    .font(.caption.bold())
                                    .foregroundColor(apiTestSuccess ? IslandPalette.positive : IslandPalette.negative)
                            }
                        }
                    }
                    .padding(14)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    // 5. Display Style & Width
                    sectionHeader(step: "\(newsStep + 2)", title: "Ada Görünümü & Uzunluğu")

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Text("Konum & Stil")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker("", selection: $appState.settings.displayStyle) {
                                ForEach(IslandDisplayStyle.allCases) { style in
                                    Text(style.title).tag(style)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 240)
                        }

                        Divider()

                        HStack {
                            Text("Çentik / Ada Uzunluğu: \(widthLabel(appState.settings.compactWidthOffset))")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Slider(
                                value: $appState.settings.compactWidthOffset,
                                in: -40...220,
                                step: 10
                            )
                            .frame(width: 240)
                        }
                    }
                    .padding(14)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .padding(20)
            }

            Divider()

            // Footer Actions
            HStack {
                if appState.settings.compactMode == .portfolioSummary && appState.portfolio.isEmpty {
                    Label("Portföy modunda veri görebilmek için yukarıdan en az 1 varlık ekle.", systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("InvestIsland'ı Başlat") {
                    appState.completeOnboarding()
                    onFinish()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 670, height: 670)
    }

    // MARK: - Inline Portfolio Setup Section

    private var portfolioSetupSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                sectionHeader(step: "2", title: "Portföyünü Ekle")
                Spacer()
                Picker("", selection: $appState.settings.baseCurrency) {
                    Text("₺ TRY").tag(AssetCurrency.try)
                    Text("$ USD").tag(AssetCurrency.usd)
                }
                .pickerStyle(.segmented)
                .frame(width: 130)
            }

            Text("Sahip olduğun hisseleri, kriptoları veya altın/döviz pozisyonlarını ekle. Dinamik Ada toplam değerini ve günlük K/Z oranını canlı hesaplasın.")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Quick preset chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("Hızlı Seç:")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    ForEach(PopularSymbols.starterWatchlist) { item in
                        Button(item.displaySymbol) {
                            posSymbol = item.symbol
                            posDisplay = item.displaySymbol
                            posName = item.name
                            posCategory = item.category
                            posCurrency = item.currency
                            if let q = appState.quotes[item.symbol] {
                                posCost = String(format: "%.2f", q.price)
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            // Compact add form
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Sembol").font(.caption2).foregroundStyle(.secondary)
                    TextField("THYAO.IS, AAPL, BTC-USD", text: $posSymbol)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: posSymbol) { _, val in
                            let t = val.trimmingCharacters(in: .whitespaces)
                            if let match = PopularSymbols.all.first(where: { $0.symbol.caseInsensitiveCompare(t) == .orderedSame }) {
                                posDisplay = match.displaySymbol
                                posName = match.name
                                posCategory = match.category
                                posCurrency = match.currency
                            } else if !t.isEmpty {
                                posDisplay = PopularSymbols.cleanDisplaySymbol(for: t)
                                posName = posDisplay
                                posCategory = PopularSymbols.inferCategory(symbol: t)
                                posCurrency = posCategory == .bist ? .try : .usd
                            }
                        }
                }
                .frame(minWidth: 140)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Adet / Miktar").font(.caption2).foregroundStyle(.secondary)
                    TextField("Örn. 100", text: $posQuantity)
                        .textFieldStyle(.roundedBorder)
                }
                .frame(width: 96)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Ort. Maliyet (\(posCurrency.symbol))").font(.caption2).foregroundStyle(.secondary)
                    TextField("Örn. 290.50", text: $posCost)
                        .textFieldStyle(.roundedBorder)
                }
                .frame(width: 118)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Birim").font(.caption2).foregroundStyle(.secondary)
                    Picker("", selection: $posCurrency) {
                        ForEach(AssetCurrency.allCases) { cur in
                            Text(cur.code).tag(cur)
                        }
                    }
                    .labelsHidden()
                }
                .frame(width: 74)

                VStack(alignment: .leading, spacing: 3) {
                    Text(" ").font(.caption2)
                    Button {
                        addInlinePosition()
                    } label: {
                        Label("Ekle", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canAddInlinePosition)
                }
            }

            // Added positions preview list
            if !appState.portfolio.isEmpty {
                Divider()
                VStack(spacing: 6) {
                    ForEach(appState.portfolio) { pos in
                        HStack(spacing: 8) {
                            Text(pos.displaySymbol)
                                .font(.subheadline.bold())
                            Text(pos.category.shortTitle)
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(IslandPalette.categoryColor(pos.category.rawValue).opacity(0.16), in: Capsule())
                            Spacer()
                            Text("\(MarketFormatting.formatQuantity(pos.quantity)) adet · Ort. \(MarketFormatting.formatPrice(pos.averageCost, currency: pos.currency))")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Button {
                                appState.deletePosition(id: pos.id)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                    }
                }
            }
        }
        .padding(14)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var parsedInlineQty: Double? {
        Double(posQuantity.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    private var parsedInlineCost: Double? {
        Double(posCost.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    private var canAddInlinePosition: Bool {
        !posSymbol.trimmingCharacters(in: .whitespaces).isEmpty
            && (parsedInlineQty ?? 0) > 0
            && (parsedInlineCost ?? -1) >= 0
    }

    private func addInlinePosition() {
        guard let qty = parsedInlineQty, let cost = parsedInlineCost else { return }
        let cleanSym = posSymbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let pos = PortfolioPosition(
            symbol: cleanSym,
            displaySymbol: posDisplay.isEmpty ? PopularSymbols.cleanDisplaySymbol(for: cleanSym) : posDisplay,
            name: posName.isEmpty ? cleanSym : posName,
            category: posCategory,
            quantity: qty,
            averageCost: cost,
            currency: posCurrency
        )
        appState.addPosition(pos)
        posQuantity = ""
        posCost = ""
    }

    // MARK: - List Flow Setup Section

    private var listFlowSetupSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(
                step: "2",
                title: appState.settings.compactMode == .popularMarkets
                    ? "Popüler Hisseler Nasıl Gösterilsin?"
                    : "Takip Listesi Nasıl Gösterilsin?"
            )

            HStack(spacing: 10) {
                ForEach(ListTransitionStyle.allCases) { style in
                    listStyleCard(style)
                }
            }

            if appState.settings.listTransitionStyle == .topMover {
                HStack {
                    Text("En yüksek değişim kriteri:")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Picker("", selection: $appState.settings.topMoverDirection) {
                        ForEach(TopMoverDirection.allCases) { dir in
                            Text(dir.title).tag(dir)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.top, 4)
            } else if appState.settings.listTransitionStyle == .fade {
                HStack {
                    Text("Geçiş süresi: \(appState.settings.tickerRotationSeconds) saniye")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { Double(appState.settings.tickerRotationSeconds) },
                            set: { appState.settings.tickerRotationSeconds = Int($0) }
                        ),
                        in: 2...12,
                        step: 1
                    )
                    .frame(width: 220)
                }
            } else if appState.settings.listTransitionStyle == .marquee {
                HStack {
                    Text("Kayma hızı:")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("", selection: $appState.settings.marqueeSpeed) {
                        Text("Yavaş").tag(24.0)
                        Text("Orta").tag(36.0)
                        Text("Hızlı").tag(54.0)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }
            }
        }
        .padding(14)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Helpers

    private func runAPITest() {
        isTestingAPI = true
        apiTestMessage = nil
        Task {
            let res = await appState.testAPIConnection()
            apiTestSuccess = res.success
            apiTestMessage = res.message
            isTestingAPI = false
        }
    }

    private func newsSourceChip(_ source: NewsSource) -> some View {
        let enabled = appState.settings.enabledNewsSources.contains(source)
        return Button {
            appState.toggleNewsSource(source)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: enabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13))
                    .foregroundColor(enabled ? IslandPalette.positive : .secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(source.title)
                        .font(.caption.bold())
                        .foregroundColor(.primary)
                    Text(source.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(
                enabled ? IslandPalette.positive.opacity(0.11) : Color.secondary.opacity(0.07),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(enabled ? IslandPalette.positive.opacity(0.5) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func widthLabel(_ offset: Double) -> String {
        if offset < 0 { return "Dar (\(Int(offset)) pt)" }
        if offset == 0 { return "Standart" }
        return "+\(Int(offset)) pt"
    }

    private func sectionHeader(step: String, title: String) -> some View {
        HStack(spacing: 8) {
            Text(step)
                .font(.caption.bold())
                .foregroundColor(.white)
                .frame(width: 20, height: 20)
                .background(IslandPalette.accent, in: Circle())
            Text(title)
                .font(.headline)
        }
    }

    private func modeCard(_ mode: CompactDisplayMode) -> some View {
        let selected = appState.settings.compactMode == mode
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                appState.settings.compactMode = mode
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: mode.systemImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(selected ? IslandPalette.accent : .secondary)
                    .frame(width: 28, height: 28)
                    .background((selected ? IslandPalette.accent : Color.gray).opacity(0.15), in: RoundedRectangle(cornerRadius: 7))

                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.title)
                        .font(.subheadline.bold())
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                    Text(mode.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                selected ? IslandPalette.accent.opacity(0.12) : Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? IslandPalette.accent : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    private func listStyleCard(_ style: ListTransitionStyle) -> some View {
        let selected = appState.settings.listTransitionStyle == style
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                appState.settings.listTransitionStyle = style
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: style.systemImage)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(selected ? IslandPalette.gold : .secondary)
                    Text(style.shortTitle)
                        .font(.subheadline.bold())
                        .foregroundColor(.primary)
                }
                Text(style.subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
            .background(
                selected ? IslandPalette.gold.opacity(0.14) : Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(selected ? IslandPalette.gold : Color.clear, lineWidth: 1.4)
            )
        }
        .buttonStyle(.plain)
    }
}
