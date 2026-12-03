import CoreLocation
import MapKit
import SwiftUI
import Combine

// MARK: - WEATHER MODEL

struct WeatherHourSummary: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let symbolName: String
    let condition: String
    let temperature: String
    let precipitationChance: Int?
    let isCurrent: Bool
}

struct WeatherDailySummary: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let symbolName: String
    let condition: String
    let high: String
    let low: String
    let precipitationChance: Int?
    let isToday: Bool
}

struct WeatherBundle: Equatable {
    let locationName: String
    let currentSymbol: String
    let currentCondition: String
    let currentTemperature: String
    let high: String
    let low: String
    let precipitationChance: Int?
    let feelsLike: String
    let wind: String
    let hours: [WeatherHourSummary]
    let days: [WeatherDailySummary]
}

// MARK: - LOCATION

@MainActor
final class LocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var authorizationStatus: CLAuthorizationStatus
    @Published var location: CLLocation?
    @Published var isResolving = false
    @Published var errorMessage: String?

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func requestLocation() async -> CLLocation? {
        errorMessage = nil

        let status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
            // Wait briefly for authorization callback
            try? await Task.sleep(for: .milliseconds(700))
        }

        let resolvedStatus = manager.authorizationStatus
        authorizationStatus = resolvedStatus

        guard resolvedStatus == .authorizedAlways || resolvedStatus == .authorizedWhenInUse else {
            if resolvedStatus == .denied || resolvedStatus == .restricted {
                errorMessage = "Platstjänster är avstängda. Aktivera dem i Inställningar för att visa vädret."
            }
            return location
        }

        if let location, location.timestamp.timeIntervalSinceNow > -1800 {
            return location
        }

        isResolving = true
        defer { isResolving = false }

        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let latest = locations.last
        location = latest
        continuation?.resume(returning: latest)
        continuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        errorMessage = "Kunde inte hämta din plats just nu."
        continuation?.resume(returning: location)
        continuation = nil
    }
}

// MARK: - WEATHER SERVICE (Open-Meteo, no API key)

private enum OpenMeteoWeatherService {
    struct Response: Decodable {
        struct Current: Decodable {
            let time: String
            let temperature2m: Double
            let apparentTemperature: Double
            let precipitationProbability: Int?
            let weatherCode: Int
            let windSpeed10m: Double
            let isDay: Int

            enum CodingKeys: String, CodingKey {
                case time
                case temperature2m = "temperature_2m"
                case apparentTemperature = "apparent_temperature"
                case precipitationProbability = "precipitation_probability"
                case weatherCode = "weather_code"
                case windSpeed10m = "wind_speed_10m"
                case isDay = "is_day"
            }
        }

        struct Hourly: Decodable {
            let time: [String]
            let temperature2m: [Double]
            let precipitationProbability: [Int]?
            let weatherCode: [Int]
            let isDay: [Int]

            enum CodingKeys: String, CodingKey {
                case time
                case temperature2m = "temperature_2m"
                case precipitationProbability = "precipitation_probability"
                case weatherCode = "weather_code"
                case isDay = "is_day"
            }
        }

        struct Daily: Decodable {
            let time: [String]
            let weatherCode: [Int]
            let temperature2mMax: [Double]
            let temperature2mMin: [Double]
            let precipitationProbabilityMax: [Int]?

            enum CodingKeys: String, CodingKey {
                case time
                case weatherCode = "weather_code"
                case temperature2mMax = "temperature_2m_max"
                case temperature2mMin = "temperature_2m_min"
                case precipitationProbabilityMax = "precipitation_probability_max"
            }
        }

        let current: Current
        let hourly: Hourly
        let daily: Daily
    }

    static func fetch(lat: Double, lon: Double) async throws -> Response {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            .init(name: "latitude", value: String(lat)),
            .init(name: "longitude", value: String(lon)),
            .init(name: "current", value: "temperature_2m,apparent_temperature,precipitation_probability,weather_code,wind_speed_10m,is_day"),
            .init(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code,is_day"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "7")
        ]
        let (data, response) = try await URLSession.shared.data(from: components.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Response.self, from: data)
    }

    static func sfSymbol(for code: Int, isDaytime: Bool) -> String {
        switch code {
        case 0: return isDaytime ? "sun.max.fill" : "moon.stars.fill"
        case 1: return isDaytime ? "sun.min.fill" : "moon.stars.fill" // mostly clear
        case 2: return isDaytime ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57: return "cloud.drizzle.fill"
        case 61, 63, 80, 81: return "cloud.rain.fill"
        case 65, 82: return "cloud.heavyrain.fill"
        case 66, 67: return "cloud.sleet.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 95: return "cloud.bolt.fill"
        case 96, 99: return "cloud.bolt.rain.fill"
        default: return isDaytime ? "cloud.sun.fill" : "cloud.moon.fill"
        }
    }

    static func conditionSV(for code: Int) -> String {
        switch code {
        case 0: return "Klart"
        case 1: return "Mestadels klart"
        case 2: return "Delvis molnigt"
        case 3: return "Mulet"
        case 45: return "Dimma"
        case 48: return "Rimdimma"
        case 51: return "Lätt duggregn"
        case 53: return "Duggregn"
        case 55: return "Tätt duggregn"
        case 56: return "Lätt underkylt duggregn"
        case 57: return "Underkylt duggregn"
        case 61: return "Lätt regn"
        case 63: return "Regn"
        case 65: return "Kraftigt regn"
        case 66: return "Lätt underkylt regn"
        case 67: return "Underkylt regn"
        case 71: return "Lätt snöfall"
        case 73: return "Snöfall"
        case 75: return "Kraftigt snöfall"
        case 77: return "Snökorn"
        case 80: return "Lätta regnskurar"
        case 81: return "Regnskurar"
        case 82: return "Kraftiga regnskurar"
        case 85: return "Lätta snöbyar"
        case 86: return "Kraftiga snöbyar"
        case 95: return "Åskväder"
        case 96: return "Åska med lätt hagel"
        case 99: return "Åska med hagel"
        default: return "Väder"
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

@MainActor
final class WeatherViewModel: ObservableObject {
    @Published var bundle: WeatherBundle?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let locationProvider = LocationProvider()
    private var lastFetch: Date?
    private var lastLocation: CLLocation?

    var authorizationStatus: CLAuthorizationStatus { locationProvider.authorizationStatus }
    var locationError: String? { locationProvider.errorMessage }

    func refreshIfNeeded() async {
        if let lastFetch, Date().timeIntervalSince(lastFetch) < 30 * 60, bundle != nil {
            return
        }
        await refresh(force: false)
    }

    func refresh(force: Bool) async {
        if isLoading { return }
        if !force, let lastFetch, Date().timeIntervalSince(lastFetch) < 30 * 60, bundle != nil {
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        guard let location = await locationProvider.requestLocation() else {
            if bundle == nil {
                errorMessage = locationProvider.errorMessage ?? "Platstjänst krävs för att visa vädret."
            }
            return
        }

        if !force, let lastLocation, location.distance(from: lastLocation) < 1500,
           let lastFetch, Date().timeIntervalSince(lastFetch) < 30 * 60, bundle != nil {
            return
        }

        do {
            let response = try await OpenMeteoWeatherService.fetch(
                lat: location.coordinate.latitude, lon: location.coordinate.longitude
            )
            let placename = await resolvePlaceName(for: location)

            let currentHourPrefix = String(response.current.time.prefix(13)) // "YYYY-MM-DDTHH"
            let hourlyCount = min(response.hourly.time.count, response.hourly.temperature2m.count, response.hourly.weatherCode.count, response.hourly.isDay.count)
            let startIndex = response.hourly.time.prefix(hourlyCount).firstIndex(where: { $0.hasPrefix(currentHourPrefix) }) ?? 0
            let endIndex = min(startIndex + 12, hourlyCount)

            let hours: [WeatherHourSummary] = (startIndex..<endIndex).enumerated().compactMap { offset, idx in
                let isDay = response.hourly.isDay[idx] == 1
                let code = response.hourly.weatherCode[idx]
                guard let time = parseLocalISO(response.hourly.time[idx]) else { return nil }
                let precip = response.hourly.precipitationProbability?[safe: idx]
                return WeatherHourSummary(
                    date: time,
                    symbolName: OpenMeteoWeatherService.sfSymbol(for: code, isDaytime: isDay),
                    condition: OpenMeteoWeatherService.conditionSV(for: code),
                    temperature: formattedTemp(response.hourly.temperature2m[idx]),
                    precipitationChance: precip,
                    isCurrent: offset == 0
                )
            }

            let dayCount = min(response.daily.time.count, response.daily.weatherCode.count, response.daily.temperature2mMax.count, response.daily.temperature2mMin.count)
            let days: [WeatherDailySummary] = (0..<dayCount).compactMap { idx in
                guard let date = parseLocalISO(response.daily.time[idx]) else { return nil }
                let code = response.daily.weatherCode[idx]
                let precip = response.daily.precipitationProbabilityMax?[safe: idx]
                return WeatherDailySummary(
                    date: date,
                    symbolName: OpenMeteoWeatherService.sfSymbol(for: code, isDaytime: true),
                    condition: OpenMeteoWeatherService.conditionSV(for: code),
                    high: formattedTemp(response.daily.temperature2mMax[idx]),
                    low: formattedTemp(response.daily.temperature2mMin[idx]),
                    precipitationChance: precip,
                    isToday: idx == 0
                )
            }

            let currentIsDay = response.current.isDay == 1
            let high = response.daily.temperature2mMax.first
            let low = response.daily.temperature2mMin.first

            bundle = WeatherBundle(
                locationName: placename,
                currentSymbol: OpenMeteoWeatherService.sfSymbol(for: response.current.weatherCode, isDaytime: currentIsDay),
                currentCondition: OpenMeteoWeatherService.conditionSV(for: response.current.weatherCode),
                currentTemperature: formattedTemp(response.current.temperature2m),
                high: formattedTemp(high),
                low: formattedTemp(low),
                precipitationChance: response.current.precipitationProbability,
                feelsLike: formattedTemp(response.current.apparentTemperature),
                wind: formattedWind(response.current.windSpeed10m),
                hours: hours,
                days: days
            )

            lastFetch = Date()
            lastLocation = location
        } catch {
            if bundle == nil {
                errorMessage = "Kunde inte hämta vädret just nu. Försök igen om en liten stund."
            }
        }
    }

    private func resolvePlaceName(for location: CLLocation) async -> String {
        guard let request = MKReverseGeocodingRequest(location: location) else {
            return "Din plats"
        }
        if let mapItems = try? await request.mapItems, let item = mapItems.first {
            if let city = item.addressRepresentations?.cityName, !city.isEmpty {
                return city
            }
            if let name = item.name, !name.isEmpty {
                return name
            }
        }
        return "Din plats"
    }

    private func formattedTemp(_ degrees: Double?) -> String {
        guard let degrees else { return "–" }
        return "\(Int(degrees.rounded()))°"
    }

    private func formattedWind(_ kph: Double?) -> String {
        guard let kph else { return "–" }
        return "\(Int(kph.rounded())) km/h"
    }

    private func parseLocalISO(_ string: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        if string.count <= 10 {
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter.date(from: string)
        }
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        if let d = formatter.date(from: String(string.prefix(16))) { return d }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: string) { return d }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: string)
    }

}


// MARK: - HEADER BUTTON

struct WeatherHeaderButton: View {
    @StateObject private var model = WeatherViewModel()
    @State private var showingSheet = false
    @State private var selectedDetent: PresentationDetent = .medium

    var body: some View {
        Button {
            selectedDetent = .medium
            showingSheet = true
        } label: {
            WeatherPillLabel(
                temperature: model.bundle?.currentTemperature ?? "–",
                location: model.bundle?.locationName ?? "",
                symbolName: model.bundle?.currentSymbol ?? "cloud.sun.fill",
                isLoading: model.isLoading && model.bundle == nil
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.bundle.map { "Öppna väder, \($0.currentTemperature)" } ?? "Öppna väder")
        .accessibilityHint("Visar dagens väder på svenska")
        .task {
            await model.refreshIfNeeded()
        }
        .sheet(isPresented: $showingSheet) {
            WeatherDetailSheet(model: model)
                .presentationDetents([.medium, .large], selection: $selectedDetent)
                .presentationDragIndicator(.visible)
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .onAppear { selectedDetent = .medium }
        }
    }
}



private struct WeatherPillLabel: View {
    let temperature: String
    let location: String
    let symbolName: String
    let isLoading: Bool

    private var pillGreen: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.24, green: 0.38, blue: 0.29, alpha: 1)
                : UIColor(red: 0.32, green: 0.44, blue: 0.34, alpha: 1)
        })
    }

    var body: some View {
        ZStack {
            if isLoading {
                ProgressView()
                    .controlSize(.small)
                    .tint(.white.opacity(0.9))
            } else {
                HStack(spacing: 0) {
                    Text(temperature)
                        .font(.system(size: 22, weight: .bold, design: .default))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Spacer(minLength: 6)

                    Text(location)
                        .font(.system(size: 14, weight: .semibold, design: .default))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.center)

                    Spacer(minLength: 6)
                    Color.clear.frame(width: 34, height: 1)
                }
                .padding(.leading, 14)
                .padding(.trailing, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                HStack {
                    Spacer(minLength: 0)
                    Image(systemName: symbolName)
                        .font(.system(size: 44, weight: .semibold, design: .default))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.white.opacity(0.95))
                        .offset(x: 8, y: 4)
                        .accessibilityHidden(true)
                }
                .padding(.trailing, 2)
            }
        }
        .frame(minWidth: 160, maxWidth: 230, minHeight: 42, maxHeight: 42)
        .background(pillGreen, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.10)))
        .clipShape(Capsule())
    }
}

#Preview("Weather Pill Conditions") {
    VStack(spacing: 12) {
        WeatherPillLabel(temperature: "18°", location: "Stockholm", symbolName: "sun.max.fill", isLoading: false)
        WeatherPillLabel(temperature: "14°", location: "Göteborg", symbolName: "cloud.sun.fill", isLoading: false)
        WeatherPillLabel(temperature: "9°", location: "Malmö", symbolName: "cloud.rain.fill", isLoading: false)
        WeatherPillLabel(temperature: "2°", location: "Umeå", symbolName: "snowflake", isLoading: false)
        WeatherPillLabel(temperature: "21°", location: "Visby", symbolName: "cloud.fill", isLoading: false)
        WeatherPillLabel(temperature: "7°", location: "Luleå", symbolName: "cloud.bolt.rain.fill", isLoading: false)
    }
    .padding(24)
    .background(CozyTheme.warmOat)
}

#Preview("Weather Pill Dark") {
    VStack(spacing: 12) {
        WeatherPillLabel(temperature: "18°", location: "Stockholm", symbolName: "sun.max.fill", isLoading: false)
        WeatherPillLabel(temperature: "14°", location: "Göteborg", symbolName: "cloud.sun.fill", isLoading: false)
        WeatherPillLabel(temperature: "9°", location: "Malmö", symbolName: "cloud.rain.fill", isLoading: false)
    }
    .padding(24)
    .background(CozyTheme.warmOat)
    .preferredColorScheme(.dark)
}
// MARK: - DETAIL SHEET

private enum WeatherSelection: Equatable {
    case current
    case hour(UUID)
    case day(UUID)
}

struct WeatherDetailSheet: View {
    @ObservedObject var model: WeatherViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selection: WeatherSelection = .current

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let bundle = model.bundle {
                        currentCard(bundle)
                        hourlyCard(bundle)
                        dailyCard(bundle)
                    } else if model.isLoading {
                        loadingCard
                    } else {
                        unavailableCard
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 28)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .task {
            await model.refreshIfNeeded()
        }
        .onChange(of: model.bundle?.locationName) { _, _ in
            selection = .current
        }
    }

    private func currentCard(_ bundle: WeatherBundle) -> some View {
        let display = displayState(for: bundle)

        return VStack(alignment: .leading, spacing: 16) {
            ZStack(alignment: .topLeading) {
                HStack {
                    Spacer(minLength: 0)
                    WeatherHeroIcon(symbolName: display.symbolName)
                        .frame(width: 170, height: 150)
                        .padding(.top, 4)
                        .padding(.trailing, -8)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Label(bundle.locationName, systemImage: "location.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.mutedCocoa)
                        .lineLimit(1)

                    Text(display.temperature)
                        .font(.system(size: 62, weight: .bold, design: .default))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .contentTransition(.numericText())

                    Text(display.condition)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(CozyTheme.warmCharcoal)
                        .contentTransition(.opacity)

                    Text(display.subtitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(CozyTheme.mutedCocoa)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(CozyTheme.forestMoss.opacity(0.08), in: Capsule())
                }
                .padding(.trailing, 120)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 10) {
                weatherPill(title: "Högst", value: display.high, symbol: "arrow.up")
                weatherPill(title: "Lägst", value: display.low, symbol: "arrow.down")
                weatherPill(title: "Nederbörd", value: display.precipitation, symbol: "drop.fill")
            }

            HStack(spacing: 10) {
                weatherPill(title: "Känns som", value: display.feelsLike, symbol: "thermometer.medium")
                weatherPill(title: "Vind", value: display.wind, symbol: "wind")
                weatherPill(title: "Nu", value: bundle.currentTemperature, symbol: "clock")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(CozyTheme.linenCream.opacity(0.96))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 14, x: 0, y: 6)
    }

    private struct DisplayState {
        let symbolName: String
        let temperature: String
        let condition: String
        let subtitle: String
        let high: String
        let low: String
        let precipitation: String
        let feelsLike: String
        let wind: String
    }

    private func displayState(for bundle: WeatherBundle) -> DisplayState {
        switch selection {
        case .hour(let id):
            if let hour = bundle.hours.first(where: { $0.id == id }) {
                return DisplayState(
                    symbolName: hour.symbolName,
                    temperature: hour.temperature,
                    condition: hour.condition,
                    subtitle: hour.isCurrent ? "Just nu" : "Kl \(hourLabel(hour.date))",
                    high: bundle.high,
                    low: bundle.low,
                    precipitation: hour.precipitationChance.map { "\($0)%" } ?? "–",
                    feelsLike: bundle.feelsLike,
                    wind: bundle.wind
                )
            }
        case .day(let id):
            if let day = bundle.days.first(where: { $0.id == id }) {
                return DisplayState(
                    symbolName: day.symbolName,
                    temperature: "\(day.high) / \(day.low)",
                    condition: day.condition,
                    subtitle: day.isToday ? "Idag" : dayLabel(day.date),
                    high: day.high,
                    low: day.low,
                    precipitation: day.precipitationChance.map { "\($0)%" } ?? "–",
                    feelsLike: bundle.feelsLike,
                    wind: bundle.wind
                )
            }
        case .current:
            break
        }

        return DisplayState(
            symbolName: bundle.currentSymbol,
            temperature: bundle.currentTemperature,
            condition: bundle.currentCondition,
            subtitle: "Just nu",
            high: bundle.high,
            low: bundle.low,
            precipitation: bundle.precipitationChance.map { "\($0)%" } ?? "–",
            feelsLike: bundle.feelsLike,
            wind: bundle.wind
        )
    }

    private func weatherPill(title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(CozyTheme.mutedCocoa)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .allowsTightening(true)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(CozyTheme.espressoBrown)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
    }

    private func hourlyCard(_ bundle: WeatherBundle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Kommande timmar", systemImage: "clock")
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(bundle.hours) { hour in
                        let isSelected = selection == .hour(hour.id) || (selection == .current && hour.isCurrent)
                        Button {
                            selection = .hour(hour.id)
                        } label: {
                            VStack(spacing: 8) {
                                Text(hour.isCurrent ? "Nu" : hourLabel(hour.date))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(CozyTheme.mutedCocoa)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)

                                Image(systemName: hour.symbolName)
                                    .font(.system(size: 20, weight: .semibold, design: .default))
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(WeatherIconColor.color(for: hour.symbolName))
                                    .frame(height: 24)

                                Text(hour.temperature)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(CozyTheme.espressoBrown)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)

                                if let chance = hour.precipitationChance, chance > 0 {
                                    Text("\(chance)%")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(WeatherIconColor.rain)
                                } else {
                                    Text(" ")
                                        .font(.caption2)
                                }
                            }
                            .frame(width: 62)
                            .padding(.vertical, 12)
                            .background(
                                isSelected ? WeatherIconColor.color(for: hour.symbolName).opacity(0.14) : CozyTheme.linenCream,
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(isSelected ? WeatherIconColor.color(for: hour.symbolName).opacity(0.35) : CozyTheme.surfaceOutline)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.surface.opacity(0.65), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
    }

    private func dailyCard(_ bundle: WeatherBundle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Kommande dagar", systemImage: "calendar")
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)

            if bundle.days.isEmpty {
                Text("Ingen prognos tillgänglig just nu.")
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(bundle.days) { day in
                        let isSelected = selection == .day(day.id)
                        Button {
                            selection = .day(day.id)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(day.isToday ? "Idag" : dayLabel(day.date))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(CozyTheme.espressoBrown)
                                    Text(day.condition)
                                        .font(.caption)
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                        .lineLimit(1)
                                }
                                .frame(width: 118, alignment: .leading)

                                Image(systemName: day.symbolName)
                                    .font(.system(size: 20, weight: .semibold, design: .default))
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(WeatherIconColor.color(for: day.symbolName))
                                    .frame(width: 30)

                                if let chance = day.precipitationChance, chance > 0 {
                                    Text("\(chance)%")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(WeatherIconColor.rain)
                                        .frame(width: 40, alignment: .leading)
                                } else {
                                    Text(" ")
                                        .font(.caption)
                                        .frame(width: 40, alignment: .leading)
                                }

                                Spacer(minLength: 0)

                                Text(day.low)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(CozyTheme.mutedCocoa)
                                    .frame(width: 40, alignment: .trailing)

                                Text(day.high)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(CozyTheme.espressoBrown)
                                    .frame(width: 40, alignment: .trailing)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                isSelected ? WeatherIconColor.color(for: day.symbolName).opacity(0.12) : CozyTheme.linenCream,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(isSelected ? WeatherIconColor.color(for: day.symbolName).opacity(0.32) : CozyTheme.surfaceOutline)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.surface.opacity(0.65), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
    }

    private var loadingCard: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
                .tint(CozyTheme.forestMoss)
            Text("Hämtar väder för din plats…")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        }
        .frame(maxWidth: .infinity)
        .padding(34)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
    }

    private var unavailableCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Väder otillgängligt", systemImage: "cloud.slash")
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)

            Text(model.errorMessage ?? model.locationError ?? "Tillåt platsåtkomst för att se dagens väder där du är.")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                Task { await model.refresh(force: true) }
            } label: {
                Label("Försök igen", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.linenCream)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(CozyTheme.forestMoss, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
    }

    private func hourLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "sv_SE")
        formatter.dateFormat = "HH"
        return formatter.string(from: date)
    }

    private func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "sv_SE")
        formatter.dateFormat = "EEE"
        let raw = formatter.string(from: date)
        return raw.prefix(1).uppercased() + raw.dropFirst()
    }
}

// MARK: - HERO ICON

// MARK: - WEATHER ICON COLOR (cozy palette)
private enum WeatherIconColor {
    static let sun = CozyTheme.honeyAmber
    static let moon = CozyTheme.softOlive
    static let cloud = CozyTheme.mutedClay
    static let rain = Color(red: 0.52, green: 0.60, blue: 0.55) // cozy blue-gray
    static let snow = CozyTheme.warmCharcoal.opacity(0.75)
    static let storm = CozyTheme.warmTerracotta
    static let fog = CozyTheme.mutedCocoa

    static func color(for symbol: String) -> Color {
        let s = symbol.lowercased()
        if s.contains("sun.max") || (s.contains("sun") && !s.contains("cloud")) { return sun }
        if s.contains("moon") { return moon }
        if s.contains("snow") || s.contains("sleet") || s.contains("hail") { return snow }
        if s.contains("bolt") { return storm }
        if s.contains("rain") || s.contains("drizzle") { return rain }
        if s.contains("fog") { return fog }
        if s.contains("cloud") { return cloud }
        return CozyTheme.forestMoss
    }
}

private struct WeatherHeroIcon: View {
    let symbolName: String

    var body: some View {
        ZStack {
            Image(systemName: symbolName)
                .font(.system(size: 96, weight: .semibold, design: .default))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(WeatherIconColor.color(for: symbolName))
                .shadow(color: WeatherIconColor.color(for: symbolName).opacity(0.16), radius: 10, x: 0, y: 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
}
