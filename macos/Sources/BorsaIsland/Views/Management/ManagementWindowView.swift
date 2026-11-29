import AppKit
import BorsaIslandCore
import SwiftUI

public struct ManagementWindowView: View {
    @ObservedObject var appState: AppState

    public var body: some View {
        NavigationSplitView {
            List(ManagementSection.allCases, selection: $appState.managementSection) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(min: 175, ideal: 195, max: 220)
            .listStyle(.sidebar)
        } detail: {
            Group {
                switch appState.managementSection {
                case .portfolio:
                    PortfolioManagementView(appState: appState)
                case .markets:
                    MarketsManagementView(appState: appState)
                case .alerts:
                    AlertsManagementView(appState: appState)
                case .settings:
                    IslandSettingsView(appState: appState)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 760, minHeight: 520)
    }
}

// MARK: - 1. Portfolio Management

private struct PortfolioManagementView: View {
    @ObservedObject var appState: AppState

    @State private var symbolText: String = "THYAO.IS"
    @State private var displaySymbolText: String = "THYAO"
    @State private var nameText: String = "Türk Hava Yolları"
    @State private var selectedCategory: MarketCategory = .bist
    @State private var selectedCurrency: AssetCurrency = .try
    @State private var quantityText: String = ""
    @State private var costText: String = ""
    @State private var notesText: String = ""
    @State private var editingId: UUID? = nil
    @State private var showQuickPick = false

    var body: some View {
        let summary = appState.portfolioSummary

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Portföy Yönetimi")
                            .font(.title2.bold())
                        Text("Pozisyonlarını ekle, Dinamik Ada canlı değerini ve K/Z oranını otomatik hesaplasın.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("Para Birimi", selection: $appState.settings.baseCurrency) {
                        Text("₺ TRY").tag(AssetCurrency.try)
                        Text("$ USD").tag(AssetCurrency.usd)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                }

                // Summary KPI Row
                HStack(spacing: 12) {
                    kpiCard(
                        title: "Toplam Değer",
                        value: MarketFormatting.formatPrice(summary.totalValue, currency: summary.baseCurrency),
                        sub: "Maliyet: \(MarketFormatting.formatPrice(summary.totalCost, currency: summary.baseCurrency))",
                        accent: .primary
                    )
                    kpiCard(
                        title: "Günlük K/Z",
                        value: MarketFormatting.formatSignedPrice(summary.dailyPnL, currency: summary.baseCurrency),
                        sub: MarketFormatting.formatPercent(summary.dailyPnLPercent),
                        accent: summary.isDailyPositive ? IslandPalette.positive : IslandPalette.negative
                    )
                    kpiCard(
                        title: "Toplam K/Z",
                        value: MarketFormatting.formatSignedPrice(summary.totalPnL, currency: summary.baseCurrency),
                        sub: MarketFormatting.formatPercent(summary.totalPnLPercent),
                        accent: summary.isTotalPositive ? IslandPalette.positive : IslandPalette.negative
                    )
                }

                // Add / Edit Position Form
                GroupBox(editingId == nil ? "Yeni Pozisyon Ekle" : "Pozisyonu Düzenle") {
                    VStack(alignment: .leading, spacing: 12) {
                        // Quick preset chips
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                Text("Hızlı Seç:")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                ForEach(PopularSymbols.starterWatchlist) { preset in
                                    Button(preset.displaySymbol) {
                                        applyPreset(preset)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }

                        HStack(spacing: 10) {
                            labeledField("Sembol (ör. THYAO.IS, AAPL, BTC-USD)") {
                                TextField("THYAO.IS", text: $symbolText)
                                    .textFieldStyle(.roundedBorder)
                                    .onChange(of: symbolText) { _, newValue in
                                        let trimmed = newValue.trimmingCharacters(in: .whitespaces)
                                        if let match = PopularSymbols.all.first(where: { $0.symbol.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                                            displaySymbolText = match.displaySymbol
                                            nameText = match.name
                                            selectedCategory = match.category
                                            selectedCurrency = match.currency
                                        } else if !trimmed.isEmpty {
                                            displaySymbolText = PopularSymbols.cleanDisplaySymbol(for: trimmed)
                                            let cat = PopularSymbols.inferCategory(symbol: trimmed)
                                            selectedCategory = cat
                                            selectedCurrency = cat == .bist ? .try : .usd
                                        }
                                    }
                            }

                            labeledField("Görünen Ad") {
                                TextField("THYAO", text: $displaySymbolText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 110)
                            }

                            labeledField("Piyasa") {
                                Picker("", selection: $selectedCategory) {
                                    ForEach(MarketCategory.allCases) { cat in
                                        Text(cat.title).tag(cat)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 130)
                            }

                            labeledField("Birim") {
                                Picker("", selection: $selectedCurrency) {
                                    ForEach(AssetCurrency.allCases) { cur in
                                        Text(cur.code).tag(cur)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 78)
                            }
                        }

                        HStack(spacing: 10) {
                            labeledField("Adet / Miktar") {
                                TextField("Örn. 100 veya 0.25", text: $quantityText)
                                    .textFieldStyle(.roundedBorder)
                            }

                            labeledField("Ortalama Maliyet (\(selectedCurrency.symbol))") {
                                TextField("Örn. 285.50", text: $costText)
                                    .textFieldStyle(.roundedBorder)
                            }

                            labeledField("Not (Opsiyonel)") {
                                TextField("Uzun vade", text: $notesText)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }

                        HStack {
                            Button(editingId == nil ? "Portföye Ekle" : "Değişiklikleri Kaydet") {
                                savePosition()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!canSave)

                            if editingId != nil {
                                Button("İptal") {
                                    resetForm()
                                }
                                .buttonStyle(.bordered)
                            }

                            Spacer()

                            if !appState.portfolio.isEmpty {
                                Button("Tümünü Temizle", role: .destructive) {
                                    appState.clearPortfolio()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                    .padding(6)
                }

                // Positions Table
                GroupBox("Mevcut Pozisyonlar (\(summary.positions.count))") {
                    if summary.positions.isEmpty {
                        Text("Henüz pozisyon bulunmuyor. Yukarıdan yeni bir varlık ekleyebilirsin.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(summary.positions) { val in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(val.position.displaySymbol)
                                                .font(.headline)
                                            Text(val.position.category.shortTitle)
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(IslandPalette.categoryColor(val.position.category.rawValue).opacity(0.18), in: Capsule())
                                        }
                                        Text("\(MarketFormatting.formatQuantity(val.position.quantity)) adet · Ort. \(MarketFormatting.formatPrice(val.position.averageCost, currency: val.position.currency)) · Güncel \(MarketFormatting.formatPrice(val.currentPrice, currency: val.position.currency))")
                                            .font(.caption)
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(MarketFormatting.formatPrice(val.currentValueBase, currency: summary.baseCurrency))
                                            .font(.headline)
                                            .monospacedDigit()
                                        Text("K/Z: \(MarketFormatting.formatSignedPrice(val.totalPnLBase, currency: summary.baseCurrency)) (\(MarketFormatting.formatPercent(val.totalPnLPercent)))")
                                            .font(.caption.bold())
                                            .monospacedDigit()
                                            .foregroundStyle(val.totalPnLBase >= 0 ? IslandPalette.positive : IslandPalette.negative)
                                    }

                                    Button {
                                        startEditing(val.position)
                                    } label: {
                                        Image(systemName: "pencil")
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)

                                    Button(role: .destructive) {
                                        appState.deletePosition(id: val.position.id)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                                .padding(.vertical, 4)

                                if val.id != summary.positions.last?.id {
                                    Divider()
                                }
                            }
                        }
                        .padding(6)
                    }
                }
            }
            .padding(20)
        }
    }

    private var parsedQuantity: Double? {
        Double(quantityText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    private var parsedCost: Double? {
        Double(costText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    private var canSave: Bool {
        !symbolText.trimmingCharacters(in: .whitespaces).isEmpty
            && (parsedQuantity ?? 0) > 0
            && (parsedCost ?? -1) >= 0
    }

    private func applyPreset(_ item: WatchlistItem) {
        symbolText = item.symbol
        displaySymbolText = item.displaySymbol
        nameText = item.name
        selectedCategory = item.category
        selectedCurrency = item.currency
        if let q = appState.quotes[item.symbol] {
            costText = String(format: "%.2f", q.price)
        }
    }

    private func startEditing(_ position: PortfolioPosition) {
        editingId = position.id
        symbolText = position.symbol
        displaySymbolText = position.displaySymbol
        nameText = position.name
        selectedCategory = position.category
        selectedCurrency = position.currency
        quantityText = String(position.quantity)
        costText = String(position.averageCost)
        notesText = position.notes
    }

    private func savePosition() {
        guard let qty = parsedQuantity, let cost = parsedCost else { return }
        let cleanSym = symbolText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cleanDisplay = displaySymbolText.trimmingCharacters(in: .whitespacesAndNewlines)
        let pos = PortfolioPosition(
            id: editingId ?? UUID(),
            symbol: cleanSym,
            displaySymbol: cleanDisplay.isEmpty ? PopularSymbols.cleanDisplaySymbol(for: cleanSym) : cleanDisplay,
            name: nameText.isEmpty ? cleanSym : nameText,
            category: selectedCategory,
            quantity: qty,
            averageCost: cost,
            currency: selectedCurrency,
            notes: notesText
        )

        if editingId != nil {
            appState.updatePosition(pos)
        } else {
            appState.addPosition(pos)
        }
        resetForm()
    }

    private func resetForm() {
        editingId = nil
        quantityText = ""
        costText = ""
        notesText = ""
    }

    private func kpiCard(title: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
                .foregroundStyle(accent)
            Text(sub)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func labeledField<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            content()
        }
    }
}

// MARK: - 2. Markets & Watchlist Management

private struct MarketsManagementView: View {
    @ObservedObject var appState: AppState
    @State private var searchQuery: String = ""
    @State private var searchResults: [SymbolSearchResult] = PopularSymbols.searchLocal(query: "")
    @State private var isSearching = false
    @State private var selectedCategory: MarketCategory? = nil
    @State private var searchTask: Task<Void, Never>? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Piyasalar & Takip Listesi")
                    .font(.title2.bold())
                Text("BIST (.IS), ABD hisseleri, Kripto paralar, Döviz ve Emtia (Gram Altın dahil) ara ve takip listene ekle.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Sembol veya şirket ara (ör. THYAO, NVDA, BTC, Altın)...", text: $searchQuery)
                        .textFieldStyle(.plain)
                    if isSearching {
                        ProgressView().controlSize(.small)
                    } else if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))

                Picker("Kategori", selection: $selectedCategory) {
                    Text("Tümü").tag(MarketCategory?.none)
                    ForEach(MarketCategory.allCases) { cat in
                        Text(cat.title).tag(MarketCategory?.some(cat))
                    }
                }
                .frame(width: 150)
            }
            .onChange(of: searchQuery) { _, newValue in
                searchTask?.cancel()
                searchTask = Task {
                    try? await Task.sleep(nanoseconds: 240_000_000)
                    guard !Task.isCancelled else { return }
                    isSearching = true
                    let results = await appState.searchSymbols(query: newValue)
                    if !Task.isCancelled {
                        searchResults = results
                        isSearching = false
                    }
                }
            }

            HSplitView {
                // Search Results
                VStack(alignment: .leading, spacing: 8) {
                    Text(searchQuery.isEmpty ? "Popüler Varlıklar" : "Arama Sonuçları")
                        .font(.headline)
                    List(filteredResults) { result in
                        let added = appState.isInWatchlist(result.symbol)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(result.displaySymbol)
                                        .font(.headline)
                                    Text(result.category.shortTitle)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(IslandPalette.categoryColor(result.category.rawValue).opacity(0.18), in: Capsule())
                                }
                                Text("\(result.name) · \(result.symbol)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button(added ? "Eklendi" : "Ekle") {
                                if added {
                                    appState.removeFromWatchlist(symbol: result.symbol)
                                } else {
                                    appState.addToWatchlist(result.toWatchlistItem())
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(added ? .gray : .accentColor)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 2)
                    }
                    .listStyle(.inset)
                }

                // Current Watchlist
                VStack(alignment: .leading, spacing: 8) {
                    Text("Takip Listen (\(appState.watchlist.count))")
                        .font(.headline)
                    List(appState.watchlist) { item in
                        let pinned = appState.settings.pinnedSymbol == item.symbol
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.displaySymbol)
                                    .font(.headline)
                                Text(item.name)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if let quote = appState.quotes[item.symbol] {
                                Text(MarketFormatting.formatPrice(quote.price, currency: quote.currency))
                                    .font(.caption.bold())
                                    .monospacedDigit()
                            }
                            Button {
                                appState.pinSymbol(item.symbol)
                            } label: {
                                Image(systemName: pinned ? "pin.fill" : "pin")
                                    .foregroundStyle(pinned ? IslandPalette.gold : .secondary)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help("Ada'ya Sabitle")

                            Button(role: .destructive) {
                                appState.removeFromWatchlist(symbol: item.symbol)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 2)
                    }
                    .listStyle(.inset)
                }
            }
        }
        .padding(20)
    }

    private var filteredResults: [SymbolSearchResult] {
        guard let cat = selectedCategory else { return searchResults }
        return searchResults.filter { $0.category == cat }
    }
}

// MARK: - 3. Alerts Management

private struct AlertsManagementView: View {
    @ObservedObject var appState: AppState
    @State private var selectedSymbol: String = ""
    @State private var selectedCondition: AlertCondition = .priceAbove
    @State private var thresholdText: String = ""
    @State private var noteText: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Fiyat & Sert Hareket Alarmları")
                        .font(.title2.bold())
                    Text("Alarm tetiklendiğinde Dinamik Ada otomatik genişleyerek canlı uyarı verir.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // Auto sharp move settings
                GroupBox("Otomatik Sert Hareket Bildirimi") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Günlük sert hareket eşiği: \(appState.settings.autoMoveAlertPercent > 0 ? "±%\(String(format: "%.1f", appState.settings.autoMoveAlertPercent))" : "Kapalı")")
                                .font(.subheadline.bold())
                            Spacer()
                            Slider(value: $appState.settings.autoMoveAlertPercent, in: 0...10, step: 0.5)
                                .frame(width: 220)
                        }
                        Toggle("Alarm tetiklendiğinde uyarı sesi çal", isOn: $appState.settings.alertSoundEnabled)
                    }
                    .padding(6)
                }

                // New Alert Form
                GroupBox("Yeni Özel Alarm Ekle") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Varlık").font(.caption).foregroundStyle(.secondary)
                                Picker("", selection: $selectedSymbol) {
                                    ForEach(appState.watchlist) { item in
                                        Text("\(item.displaySymbol) (\(item.name))").tag(item.symbol)
                                    }
                                }
                                .labelsHidden()
                                .frame(minWidth: 200)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Koşul").font(.caption).foregroundStyle(.secondary)
                                Picker("", selection: $selectedCondition) {
                                    ForEach(AlertCondition.allCases) { cond in
                                        Text(cond.title).tag(cond)
                                    }
                                }
                                .labelsHidden()
                                .frame(minWidth: 200)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(selectedCondition.isPercentage ? "Eşik (%)" : "Hedef Fiyat")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField(selectedCondition.isPercentage ? "Örn. 3.5" : "Örn. 325.00", text: $thresholdText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 110)
                            }
                        }

                        HStack {
                            TextField("Özel bildirim notu (opsiyonel)", text: $noteText)
                                .textFieldStyle(.roundedBorder)
                            Button("Alarm Ekle") {
                                addAlert()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(parsedThreshold == nil || selectedSymbol.isEmpty)
                        }
                    }
                    .padding(6)
                }

                // Active Alerts List
                GroupBox("Kayıtlı Alarmlar (\(appState.alerts.count))") {
                    if appState.alerts.isEmpty {
                        Text("Henüz kayıtlı özel alarm yok.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 20)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(appState.alerts) { alert in
                                HStack {
                                    Text(alert.condition.shortBadge)
                                        .font(.headline)
                                        .foregroundStyle(IslandPalette.gold)
                                        .frame(width: 34)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(alert.displaySymbol).font(.headline)
                                        let target = alert.condition.isPercentage
                                            ? "%\(String(format: "%.1f", alert.threshold))"
                                            : MarketFormatting.formatPrice(alert.threshold, currency: appState.displayName(for: alert.symbol).currency)
                                        Text("\(alert.condition.title) · \(target)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Toggle("", isOn: Binding(
                                        get: { alert.isEnabled },
                                        set: { _ in appState.toggleAlert(id: alert.id) }
                                    ))
                                    .labelsHidden()
                                    Button(role: .destructive) {
                                        appState.deleteAlert(id: alert.id)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }
                        .padding(6)
                    }
                }
            }
            .padding(20)
        }
        .onAppear {
            if selectedSymbol.isEmpty {
                selectedSymbol = appState.watchlist.first?.symbol ?? ""
            }
        }
    }

    private var parsedThreshold: Double? {
        Double(thresholdText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    private func addAlert() {
        guard let threshold = parsedThreshold, !selectedSymbol.isEmpty else { return }
        let meta = appState.displayName(for: selectedSymbol)
        let alert = PriceAlert(
            symbol: selectedSymbol,
            displaySymbol: meta.displaySymbol,
            condition: selectedCondition,
            threshold: threshold,
            note: noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        appState.addAlert(alert)
        thresholdText = ""
        noteText = ""
    }
}

// MARK: - 4. Dynamic Island Settings

private struct IslandSettingsView: View {
    @ObservedObject var appState: AppState
    @State private var apiTestMessage: String? = nil
    @State private var apiTestSuccess: Bool = false
    @State private var isTestingAPI: Bool = false

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    BrandLogoView(size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("InvestIsland")
                            .font(.headline)
                        Text("Dinamik Ada Borsa, Kripto, Döviz & Portföy Takibi")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Kurulum Sihirbazını Aç") {
                        appState.openOnboarding()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }

            Section("Piyasa Verisi & Gecikmesiz Canlı API") {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: appState.isUsingDelayedData ? "clock.badge.exclamationmark.fill" : "bolt.shield.fill")
                        .font(.system(size: 15))
                        .foregroundColor(appState.isUsingDelayedData ? IslandPalette.gold : IslandPalette.positive)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            appState.isUsingDelayedData
                                ? "Ücretsiz Yahoo Finance verileri bazı borsalarda ~15 dk gecikmeli olabilir."
                                : "Gerçek zamanlı API aktif: \(appState.settings.dataProvider.shortBadge)"
                        )
                        .font(.subheadline.bold())
                        Text(appState.settings.dataProvider.helpDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Picker("Veri Sağlayıcı", selection: $appState.settings.dataProvider) {
                    ForEach(MarketDataProvider.allCases) { provider in
                        Text(provider.title).tag(provider)
                    }
                }

                if appState.settings.dataProvider.requiresAPIKey {
                    HStack(spacing: 8) {
                        SecureField("API Anahtarı (API Key)", text: $appState.settings.apiKey)
                            .textFieldStyle(.roundedBorder)

                        Button(isTestingAPI ? "Test Ediliyor..." : "Bağlantıyı Test Et") {
                            isTestingAPI = true
                            apiTestMessage = nil
                            Task {
                                let res = await appState.testAPIConnection()
                                apiTestSuccess = res.success
                                apiTestMessage = res.message
                                isTestingAPI = false
                            }
                        }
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

                Picker("Ana Portföy Para Birimi", selection: $appState.settings.baseCurrency) {
                    Text("Türk Lirası (₺ TRY)").tag(AssetCurrency.try)
                    Text("ABD Doları ($ USD)").tag(AssetCurrency.usd)
                }

                Picker("Canlı Veri Yenileme Sıklığı", selection: $appState.settings.refreshIntervalSeconds) {
                    Text("15 saniye").tag(15)
                    Text("30 saniye").tag(30)
                    Text("60 saniye").tag(60)
                    Text("120 saniye").tag(120)
                }

                Button("Verileri Şimdi Yenile") {
                    Task { await appState.refreshMarketData() }
                }
            }

            Section("Haber Kaynakları & Bildirimler") {
                Toggle("Önemli piyasa haberleri Dinamik Ada'da bildirilsin", isOn: $appState.settings.newsNotificationsEnabled)

                if appState.settings.newsNotificationsEnabled {
                    Picker("Haber Kapsamı", selection: $appState.settings.newsScope) {
                        ForEach(NewsScope.allCases) { scope in
                            Text(scope.title).tag(scope)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Aktif Haber Kaynakları:")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    ForEach(NewsSource.allCases) { source in
                        Toggle(isOn: Binding(
                            get: { appState.settings.enabledNewsSources.contains(source) },
                            set: { _ in appState.toggleNewsSource(source) }
                        )) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(source.title).font(.subheadline)
                                Text(source.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)

                Button("Haberleri Yenile") {
                    Task { await appState.refreshNews(notifyNewImportant: false) }
                }
            }

            Section("Dinamik Ada Görünümü & Modlar") {
                Toggle("Dinamik Ada'yı Göster", isOn: $appState.settings.isIslandVisible)

                Picker("Görünüm Stili", selection: $appState.settings.displayStyle) {
                    ForEach(IslandDisplayStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }

                HStack {
                    Text("Çentik / Ada Uzunluğu (\(appState.settings.compactWidthOffset >= 0 ? "+\(Int(appState.settings.compactWidthOffset))" : "\(Int(appState.settings.compactWidthOffset))") pt)")
                    Spacer()
                    Slider(
                        value: $appState.settings.compactWidthOffset,
                        in: -40...220,
                        step: 10
                    )
                    .frame(width: 210)
                    Button("Sıfırla") {
                        appState.settings.compactWidthOffset = 20
                    }
                    .controlSize(.small)
                }

                Picker("Gösterim Modu", selection: $appState.settings.compactMode) {
                    ForEach(CompactDisplayMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.systemImage).tag(mode)
                    }
                }

                if appState.settings.compactMode.usesListFlow {
                    Picker("Liste Akış Stili", selection: $appState.settings.listTransitionStyle) {
                        ForEach(ListTransitionStyle.allCases) { style in
                            Label(style.title, systemImage: style.systemImage).tag(style)
                        }
                    }

                    if appState.settings.listTransitionStyle == .topMover {
                        Picker("En Yüksek Değişim Kriteri", selection: $appState.settings.topMoverDirection) {
                            ForEach(TopMoverDirection.allCases) { dir in
                                Text(dir.title).tag(dir)
                            }
                        }
                    } else if appState.settings.listTransitionStyle == .fade {
                        Picker("Fade Geçiş Süresi", selection: $appState.settings.tickerRotationSeconds) {
                            Text("2 saniye").tag(2)
                            Text("4 saniye").tag(4)
                            Text("6 saniye").tag(6)
                            Text("10 saniye").tag(10)
                        }
                    } else if appState.settings.listTransitionStyle == .marquee {
                        Picker("Kayan Ekran (Marquee) Hızı", selection: $appState.settings.marqueeSpeed) {
                            Text("Yavaş").tag(24.0)
                            Text("Orta").tag(36.0)
                            Text("Hızlı").tag(54.0)
                        }
                    }
                }

                Picker("Hedef Ekran", selection: $appState.settings.preferredScreenName) {
                    Text("Otomatik (Çentikli / Ana Ekran)").tag(String?.none)
                    ForEach(NSScreen.screens, id: \.localizedName) { screen in
                        Text(screen.localizedName).tag(String?.some(screen.localizedName))
                    }
                }

                Toggle("Gizlilik Modu (Tutarları Gizle)", isOn: $appState.settings.privacyMode)
            }

            Section("Etkileşim & Animasyon") {
                Toggle("İmleç üzerine gelince otomatik genişlet (Hover)", isOn: $appState.settings.hoverToExpand)

                if appState.settings.hoverToExpand {
                    HStack {
                        Text("Hover açılma gecikmesi: \(appState.settings.hoverDelayMs) ms")
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { Double(appState.settings.hoverDelayMs) },
                                set: { appState.settings.hoverDelayMs = Int($0) }
                            ),
                            in: 60...450,
                            step: 20
                        )
                        .frame(width: 200)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding(8)
    }
}
