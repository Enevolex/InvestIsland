import AppKit
import BorsaIslandCore
import SwiftUI

public struct ManagementWindowView: View {
    @ObservedObject var appState: AppState

    public var body: some View {
        NavigationSplitView {
            List(ManagementSection.allCases, selection: $appState.managementSection) { section in
                Label(section.title(in: appState.lang), systemImage: section.systemImage)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(min: 185, ideal: 205, max: 230)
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
        .frame(minWidth: 780, minHeight: 540)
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

    private var lang: ResolvedLanguage { appState.lang }
    private func t(_ tr: String, _ en: String) -> String { lang.text(tr, en) }

    var body: some View {
        let summary = appState.portfolioSummary

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(t("Portföy Yönetimi", "Portfolio Management"))
                            .font(.title2.bold())
                        Text(t("Pozisyonlarını ekle, Dinamik Ada canlı değerini ve K/Z oranını otomatik hesaplasın.", "Add your positions so Dynamic Island automatically tracks your live valuation and P&L."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker(t("Para Birimi", "Currency"), selection: $appState.settings.baseCurrency) {
                        Text("₺ TRY").tag(AssetCurrency.try)
                        Text("$ USD").tag(AssetCurrency.usd)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                }

                HStack(spacing: 12) {
                    kpiCard(
                        title: t("Toplam Değer", "Total Value"),
                        value: MarketFormatting.formatPrice(summary.totalValue, currency: summary.baseCurrency),
                        sub: "\(t("Maliyet", "Cost")): \(MarketFormatting.formatPrice(summary.totalCost, currency: summary.baseCurrency))",
                        accent: .primary
                    )
                    kpiCard(
                        title: t("Günlük K/Z", "Daily P&L"),
                        value: MarketFormatting.formatSignedPrice(summary.dailyPnL, currency: summary.baseCurrency),
                        sub: MarketFormatting.formatPercent(summary.dailyPnLPercent),
                        accent: summary.isDailyPositive ? IslandPalette.positive : IslandPalette.negative
                    )
                    kpiCard(
                        title: t("Toplam K/Z", "Total P&L"),
                        value: MarketFormatting.formatSignedPrice(summary.totalPnL, currency: summary.baseCurrency),
                        sub: MarketFormatting.formatPercent(summary.totalPnLPercent),
                        accent: summary.isTotalPositive ? IslandPalette.positive : IslandPalette.negative
                    )
                }

                GroupBox(editingId == nil ? t("Yeni Pozisyon Ekle", "Add New Position") : t("Pozisyonu Düzenle", "Edit Position")) {
                    VStack(alignment: .leading, spacing: 12) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                Text(t("Hızlı Seç:", "Quick Pick:"))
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
                            labeledField(t("Sembol (ör. THYAO.IS, AAPL, BTC-USD)", "Symbol (e.g. AAPL, THYAO.IS, BTC-USD)")) {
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

                            labeledField(t("Görünen Ad", "Display Name")) {
                                TextField("THYAO", text: $displaySymbolText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 110)
                            }

                            labeledField(t("Piyasa", "Market")) {
                                Picker("", selection: $selectedCategory) {
                                    ForEach(MarketCategory.allCases) { cat in
                                        Text(cat.title(in: lang)).tag(cat)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 135)
                            }

                            labeledField(t("Birim", "Currency")) {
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
                            labeledField(t("Adet / Miktar", "Quantity")) {
                                TextField(t("Örn. 100 veya 0.25", "e.g. 100 or 0.25"), text: $quantityText)
                                    .textFieldStyle(.roundedBorder)
                            }

                            labeledField("\(t("Ortalama Maliyet", "Average Cost")) (\(selectedCurrency.symbol))") {
                                TextField(t("Örn. 285.50", "e.g. 210.50"), text: $costText)
                                    .textFieldStyle(.roundedBorder)
                            }

                            labeledField(t("Not (Opsiyonel)", "Notes (Optional)")) {
                                TextField(t("Uzun vade", "Long term"), text: $notesText)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }

                        HStack {
                            Button(editingId == nil ? t("Portföye Ekle", "Add to Portfolio") : t("Değişiklikleri Kaydet", "Save Changes")) {
                                savePosition()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!canSave)

                            if editingId != nil {
                                Button(t("İptal", "Cancel")) {
                                    resetForm()
                                }
                                .buttonStyle(.bordered)
                            }

                            Spacer()

                            if !appState.portfolio.isEmpty {
                                Button(t("Tümünü Temizle", "Clear All"), role: .destructive) {
                                    appState.clearPortfolio()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                    .padding(6)
                }

                GroupBox("\(t("Mevcut Pozisyonlar", "Current Positions")) (\(summary.positions.count))") {
                    if summary.positions.isEmpty {
                        Text(t("Henüz pozisyon bulunmuyor. Yukarıdan yeni bir varlık ekleyebilirsin.", "No positions yet. Add your first holding above."))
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
                                            Text(val.position.category.shortTitle(in: lang))
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(IslandPalette.categoryColor(val.position.category.rawValue).opacity(0.18), in: Capsule())
                                        }
                                        Text("\(MarketFormatting.formatQuantity(val.position.quantity)) · \(t("Ort.", "Avg")) \(MarketFormatting.formatPrice(val.position.averageCost, currency: val.position.currency)) · \(t("Güncel", "Now")) \(MarketFormatting.formatPrice(val.currentPrice, currency: val.position.currency))")
                                            .font(.caption)
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(MarketFormatting.formatPrice(val.currentValueBase, currency: summary.baseCurrency))
                                            .font(.headline)
                                            .monospacedDigit()
                                        Text("\(t("K/Z", "P&L")): \(MarketFormatting.formatSignedPrice(val.totalPnLBase, currency: summary.baseCurrency)) (\(MarketFormatting.formatPercent(val.totalPnLPercent)))")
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

    private var lang: ResolvedLanguage { appState.lang }
    private func t(_ tr: String, _ en: String) -> String { lang.text(tr, en) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(t("Piyasalar & Takip Listesi", "Markets & Watchlist"))
                    .font(.title2.bold())
                Text(t("BIST (.IS), ABD hisseleri, Kripto paralar, Döviz ve Emtia (Gram Altın dahil) ara ve takip listene ekle.", "Search BIST (.IS), US equities, Crypto, FX & Commodities (including Gram Gold) and add them to your watchlist."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(t("Sembol veya şirket ara (ör. THYAO, NVDA, BTC, Altın)...", "Search symbol or company (e.g. AAPL, NVDA, BTC, THYAO)..."), text: $searchQuery)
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

                Picker(t("Kategori", "Category"), selection: $selectedCategory) {
                    Text(t("Tümü", "All")).tag(MarketCategory?.none)
                    ForEach(MarketCategory.allCases) { cat in
                        Text(cat.title(in: lang)).tag(MarketCategory?.some(cat))
                    }
                }
                .frame(width: 160)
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
                VStack(alignment: .leading, spacing: 8) {
                    Text(searchQuery.isEmpty ? t("Popüler Varlıklar", "Popular Assets") : t("Arama Sonuçları", "Search Results"))
                        .font(.headline)
                    List(filteredResults) { result in
                        let added = appState.isInWatchlist(result.symbol)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(result.displaySymbol)
                                        .font(.headline)
                                    Text(result.category.shortTitle(in: lang))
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
                            Button(added ? t("Eklendi", "Added") : t("Ekle", "Add")) {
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

                VStack(alignment: .leading, spacing: 8) {
                    Text("\(t("Takip Listen", "Your Watchlist")) (\(appState.watchlist.count))")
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
                            .help(t("Ada'ya Sabitle", "Pin to Island"))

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

    private var lang: ResolvedLanguage { appState.lang }
    private func t(_ tr: String, _ en: String) -> String { lang.text(tr, en) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(t("Fiyat & Sert Hareket Alarmları", "Price & Sharp-Move Alerts"))
                        .font(.title2.bold())
                    Text(t("Alarm tetiklendiğinde Dinamik Ada otomatik genişleyerek canlı uyarı verir.", "When triggered, Dynamic Island smoothly expands with a live alert banner."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                GroupBox(t("Otomatik Sert Hareket Bildirimi", "Automatic Sharp-Move Detection")) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("\(t("Günlük sert hareket eşiği", "Daily sharp-move threshold")): \(appState.settings.autoMoveAlertPercent > 0 ? "±\(String(format: "%.1f", appState.settings.autoMoveAlertPercent))%" : t("Kapalı", "Off"))")
                                .font(.subheadline.bold())
                            Spacer()
                            Slider(value: $appState.settings.autoMoveAlertPercent, in: 0...10, step: 0.5)
                                .frame(width: 220)
                        }
                        Toggle(t("Alarm tetiklendiğinde uyarı sesi çal", "Play sound when alert triggers"), isOn: $appState.settings.alertSoundEnabled)
                    }
                    .padding(6)
                }

                GroupBox(t("Yeni Özel Alarm Ekle", "Create Custom Price Alert")) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(t("Varlık", "Asset")).font(.caption).foregroundStyle(.secondary)
                                Picker("", selection: $selectedSymbol) {
                                    ForEach(appState.watchlist) { item in
                                        Text("\(item.displaySymbol) (\(item.name))").tag(item.symbol)
                                    }
                                }
                                .labelsHidden()
                                .frame(minWidth: 200)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(t("Koşul", "Condition")).font(.caption).foregroundStyle(.secondary)
                                Picker("", selection: $selectedCondition) {
                                    ForEach(AlertCondition.allCases) { cond in
                                        Text(cond.title(in: lang)).tag(cond)
                                    }
                                }
                                .labelsHidden()
                                .frame(minWidth: 200)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(selectedCondition.isPercentage ? t("Eşik (%)", "Threshold (%)") : t("Hedef Fiyat", "Target Price"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField(selectedCondition.isPercentage ? "3.5" : "325.00", text: $thresholdText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 110)
                            }
                        }

                        HStack {
                            TextField(t("Özel bildirim notu (opsiyonel)", "Custom alert note (optional)"), text: $noteText)
                                .textFieldStyle(.roundedBorder)
                            Button(t("Alarm Ekle", "Add Alert")) {
                                addAlert()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(parsedThreshold == nil || selectedSymbol.isEmpty)
                        }
                    }
                    .padding(6)
                }

                GroupBox("\(t("Kayıtlı Alarmlar", "Saved Alerts")) (\(appState.alerts.count))") {
                    if appState.alerts.isEmpty {
                        Text(t("Henüz kayıtlı özel alarm yok.", "No custom alerts saved yet."))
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
                                            ? "\(String(format: "%.1f", alert.threshold))%"
                                            : MarketFormatting.formatPrice(alert.threshold, currency: appState.displayName(for: alert.symbol).currency)
                                        Text("\(alert.condition.title(in: lang)) · \(target)")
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

// MARK: - 4. Dynamic Island & News & API Settings

private struct IslandSettingsView: View {
    @ObservedObject var appState: AppState
    @State private var apiTestMessage: String? = nil
    @State private var apiTestSuccess: Bool = false
    @State private var isTestingAPI: Bool = false

    private var lang: ResolvedLanguage { appState.lang }
    private func t(_ tr: String, _ en: String) -> String { lang.text(tr, en) }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    BrandLogoView(size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("InvestIsland")
                            .font(.headline)
                        Text(t("Dinamik Ada Borsa, Kripto, Döviz & Portföy Takibi", "Dynamic Island Stock, Crypto, FX & Portfolio Tracker"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(t("Kurulum Sihirbazını Aç", "Open Setup Wizard")) {
                        appState.openOnboarding()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                Picker(t("Dil / Language", "Language / Dil"), selection: $appState.settings.language) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.displayName(in: lang)).tag(option)
                    }
                }
            }

            Section(t("Piyasa Verisi & Gecikmesiz Canlı API", "Market Data & Real-Time API")) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: appState.isUsingDelayedData ? "clock.badge.exclamationmark.fill" : "bolt.shield.fill")
                        .font(.system(size: 15))
                        .foregroundColor(appState.isUsingDelayedData ? IslandPalette.gold : IslandPalette.positive)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            appState.isUsingDelayedData
                                ? t("Ücretsiz Yahoo Finance verileri bazı borsalarda ~15 dk gecikmeli olabilir.", "Free Yahoo Finance quotes may be delayed by ~15 minutes on some exchanges.")
                                : "\(t("Gerçek zamanlı API aktif", "Real-time API active")): \(appState.settings.dataProvider.shortBadge(in: lang))"
                        )
                        .font(.subheadline.bold())
                        Text(appState.settings.dataProvider.helpDescription(in: lang))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Picker(t("Veri Sağlayıcı", "Data Provider"), selection: $appState.settings.dataProvider) {
                    ForEach(MarketDataProvider.allCases) { provider in
                        Text(provider.title(in: lang)).tag(provider)
                    }
                }

                if appState.settings.dataProvider.requiresAPIKey {
                    HStack(spacing: 8) {
                        SecureField(t("API Anahtarı (API Key)", "API Key"), text: $appState.settings.apiKey)
                            .textFieldStyle(.roundedBorder)

                        Button(isTestingAPI ? t("Doğrulanıyor...", "Verifying...") : t("Bağlantıyı Doğrula", "Verify Connection")) {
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

                        Button(t("API Key Al", "Get API Key")) {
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

                Picker(t("Ana Portföy Para Birimi", "Portfolio Base Currency"), selection: $appState.settings.baseCurrency) {
                    Text(t("Türk Lirası (₺ TRY)", "Turkish Lira (₺ TRY)")).tag(AssetCurrency.try)
                    Text(t("ABD Doları ($ USD)", "US Dollar ($ USD)")).tag(AssetCurrency.usd)
                }

                Picker(t("Canlı Veri Yenileme Sıklığı", "Refresh Interval"), selection: $appState.settings.refreshIntervalSeconds) {
                    Text(t("15 saniye", "15 seconds")).tag(15)
                    Text(t("30 saniye", "30 seconds")).tag(30)
                    Text(t("60 saniye", "60 seconds")).tag(60)
                    Text(t("120 saniye", "120 seconds")).tag(120)
                }

                Button(t("Verileri Şimdi Yenile", "Refresh Data Now")) {
                    Task { await appState.refreshMarketData() }
                }
            }

            Section(t("Haber Kaynakları & Bildirimler", "News Sources & Notifications")) {
                Toggle(t("Önemli piyasa haberleri Dinamik Ada'da bildirilsin", "Show breaking market news in Dynamic Island"), isOn: $appState.settings.newsNotificationsEnabled)

                if appState.settings.newsNotificationsEnabled {
                    Picker(t("Haber Bildirim Filtresi", "News Notification Filter"), selection: $appState.settings.newsScope) {
                        ForEach(NewsScope.allCases) { scope in
                            Text(scope.title(in: lang)).tag(scope)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        TextField(
                            t("Özel Filtre Kelimeleri (ör. THYAO, temettü, faiz, altın)", "Custom Filter Keywords (e.g. AAPL, earnings, Fed, gold)"),
                            text: $appState.settings.newsFilterKeywords
                        )
                        .textFieldStyle(.roundedBorder)
                        Text(t(
                            "Yalnızca portföy/takip listendeki varlıklarla, özel kelimelerinle veya seçtiğin kapsamdaki kritik gelişmelerle eşleşen güncel haberler bildirilir (en az 10 dk arayla).",
                            "Only fresh headlines matching your portfolio, watchlist, custom keywords, or selected critical scope trigger live banners (min. 10 min cooldown)."
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(t("Aktif Haber Kaynakları:", "Enabled News Sources:"))
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    ForEach(NewsSource.allCases) { source in
                        Toggle(isOn: Binding(
                            get: { appState.settings.enabledNewsSources.contains(source) },
                            set: { _ in appState.toggleNewsSource(source) }
                        )) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(source.title).font(.subheadline)
                                Text(source.subtitle(in: lang)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)

                Button(t("Haberleri Yenile", "Refresh News")) {
                    Task { await appState.refreshNews(notifyNewImportant: false) }
                }
            }

            Section(t("Dinamik Ada Görünümü & Modlar", "Dynamic Island Appearance & Modes")) {
                Toggle(t("Dinamik Ada'yı Göster", "Show Dynamic Island"), isOn: $appState.settings.isIslandVisible)

                Picker(t("Görünüm Stili", "Display Style"), selection: $appState.settings.displayStyle) {
                    ForEach(IslandDisplayStyle.allCases) { style in
                        Text(style.title(in: lang)).tag(style)
                    }
                }

                HStack {
                    Text("\(t("Çentik / Ada Uzunluğu", "Notch / Island Width")) (\(appState.settings.compactWidthOffset >= 0 ? "+\(Int(appState.settings.compactWidthOffset))" : "\(Int(appState.settings.compactWidthOffset))") pt)")
                    Spacer()
                    Slider(
                        value: $appState.settings.compactWidthOffset,
                        in: -40...220,
                        step: 10
                    )
                    .frame(width: 210)
                    Button(t("Sıfırla", "Reset")) {
                        appState.settings.compactWidthOffset = 20
                    }
                    .controlSize(.small)
                }

                Picker(t("Gösterim Modu", "Display Mode"), selection: $appState.settings.compactMode) {
                    ForEach(CompactDisplayMode.allCases) { mode in
                        Label(mode.title(in: lang), systemImage: mode.systemImage).tag(mode)
                    }
                }

                if appState.settings.compactMode.usesListFlow {
                    Picker(t("Liste Akış Stili", "List Flow Style"), selection: $appState.settings.listTransitionStyle) {
                        ForEach(ListTransitionStyle.allCases) { style in
                            Label(style.title(in: lang), systemImage: style.systemImage).tag(style)
                        }
                    }

                    if appState.settings.listTransitionStyle == .topMover {
                        Picker(t("En Yüksek Değişim Kriteri", "Top Mover Criteria"), selection: $appState.settings.topMoverDirection) {
                            ForEach(TopMoverDirection.allCases) { dir in
                                Text(dir.title(in: lang)).tag(dir)
                            }
                        }
                    } else if appState.settings.listTransitionStyle == .fade {
                        Picker(t("Fade Geçiş Süresi", "Fade Interval"), selection: $appState.settings.tickerRotationSeconds) {
                            Text(t("2 saniye", "2 seconds")).tag(2)
                            Text(t("4 saniye", "4 seconds")).tag(4)
                            Text(t("6 saniye", "6 seconds")).tag(6)
                            Text(t("10 saniye", "10 seconds")).tag(10)
                        }
                    } else if appState.settings.listTransitionStyle == .marquee {
                        Picker(t("Kayan Ekran (Marquee) Hızı", "Marquee Scroll Speed"), selection: $appState.settings.marqueeSpeed) {
                            Text(t("Yavaş", "Slow")).tag(24.0)
                            Text(t("Orta", "Medium")).tag(36.0)
                            Text(t("Hızlı", "Fast")).tag(54.0)
                        }
                    }
                }

                Picker(t("Hedef Ekran", "Target Display"), selection: $appState.settings.preferredScreenName) {
                    Text(t("Otomatik (Çentikli / Ana Ekran)", "Automatic (Notch / Primary)")).tag(String?.none)
                    ForEach(NSScreen.screens, id: \.localizedName) { screen in
                        Text(screen.localizedName).tag(String?.some(screen.localizedName))
                    }
                }

                Toggle(t("Gizlilik Modu (Tutarları Gizle)", "Privacy Mode (Hide Balances)"), isOn: $appState.settings.privacyMode)
            }

            Section(t("Etkileşim & Animasyon", "Interaction & Animation")) {
                Toggle(t("İmleç üzerine gelince otomatik genişlet (Hover)", "Expand automatically on hover"), isOn: $appState.settings.hoverToExpand)

                if appState.settings.hoverToExpand {
                    HStack {
                        Text("\(t("Hover açılma gecikmesi", "Hover open delay")): \(appState.settings.hoverDelayMs) ms")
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
