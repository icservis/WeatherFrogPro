import XCTest

/// How the phone is set while the pages are walked.
enum Look {
    /// Czech, whose words are the longer ones, by day.
    case light
    /// English, at night.
    case dark
    /// Czech in the largest text there is.
    case largestText

    var isCzech: Bool { self != .dark }

    var appearance: XCUIDevice.Appearance { self == .dark ? .dark : .light }

    var arguments: [String] {
        let language = isCzech
            ? ["-AppleLanguages", "(cs)", "-AppleLocale", "cs_CZ"]
            : ["-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        let size = self == .largestText ? "AccessibilityXXXL" : "L"
        return language + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"]
    }
}

/// The words of the app that the walk looks for, as they stand in Localizable.xcstrings.
enum Word {
    case places, hidePlaces, chart, find, settings, edit, done, map, close, back, about, licence, credits, frog, now
    case expanded, collapsed, sources, warningDetails, warning, middleOfMap, showWeather, pin, ownName, mapLegal
    case rename, retry, loading, offline, welcome, useLocation, pinned, sampleNote, mark, localTime
    case feelsLike, pressure, humidity, uvIndex, visibility, dewPoint
    case undo, remove
    case onMap, road, roadTitle, showDrive, hideDrive, dayOfLeaving

    func text(_ look: Look) -> String { look.isCzech ? both.czech : both.english }

    private var both: (english: String, czech: String) {
        switch self {
        case .places: ("Places", "Místa")
        case .hidePlaces: ("Hide Places", "Skrýt místa")
        case .chart: ("Chart", "Graf")
        case .find: ("Find a town", "Najít město")
        case .settings: ("Settings", "Nastavení")
        case .edit: ("Edit", "Upravit")
        case .done: ("Done", "Hotovo")
        case .map: ("Choose on a map", "Vybrat na mapě")
        // Under its picture. The button around it says the longer words.
        case .onMap: ("On a map", "Na mapě")
        case .road: ("On the road", "Na cestě")
        case .roadTitle: ("Weather on the road", "Počasí na cestě")
        case .showDrive: ("Show the drive", "Zobrazit průběh cesty")
        case .dayOfLeaving: ("Day and time of leaving", "Den a čas odjezdu")
        case .hideDrive: ("Hide the drive", "Skrýt průběh cesty")
        case .close: ("Close", "Zavřít")
        case .back: ("Back", "Zpět")
        case .about: ("About WeatherFrog", "O aplikaci WeatherFrog")
        case .licence: ("User licence", "Uživatelská licence")
        case .credits: ("Credits", "Poděkování")
        case .frog: ("Frog", "Žába")
        case .now: ("Back to now", "Zpět na teď")
        case .expanded: ("Expanded", "Rozbaleno")
        case .collapsed: ("Collapsed", "Sbaleno")
        case .sources: ("Other data sources", "Další zdroje dat")
        case .warningDetails: ("Details of the warning", "Podrobnosti výstrahy")
        case .warning: ("Official warning", "Oficiální výstraha")
        case .middleOfMap: ("Use the middle of the map", "Použít střed mapy")
        case .showWeather: ("Show weather", "Zobrazit počasí")
        case .retry: ("Try again", "Zkusit znovu")
        case .loading: ("Loading the weather…", "Načítá se počasí…")
        case .offline: (
            "The weather service can't be reached. Check your internet connection.",
            "Služba s počasím není dostupná. Zkontrolujte připojení k internetu.")
        case .welcome: (
            "Pick a town, and the frog will tell you its weather.",
            "Vyberte město a žába vám řekne, jaké tam je počasí.")
        case .useLocation: ("Use my location", "Použít moji polohu")
        case .rename: ("Rename", "Přejmenovat")
        case .pinned: ("Pinned", "Připnuté")
        case .sampleNote: ("Sample, not real weather", "Ukázka, ne skutečné počasí")
        // Stands in builds without a licence file in the place of Apple's mark.
        case .mark: ("MARK", "MARK")
        case .localTime: ("Shown in local time", "Časy jsou místní")
        case .pin: ("Pin", "Připnout")
        case .ownName: ("Your own name (optional)", "Vlastní název (nepovinné)")
        // Written by the system.
        case .mapLegal: ("Legal", "Licence")
        case .feelsLike: ("Feels like", "Pocitově")
        case .pressure: ("Pressure", "Tlak")
        case .humidity: ("Humidity", "Vlhkost")
        case .uvIndex: ("UV index", "UV index")
        case .visibility: ("Visibility", "Dohlednost")
        case .dewPoint: ("Dew point", "Rosný bod")
        case .undo: ("Undo", "Vrátit")
        case .remove: ("Remove", "Odebrat")
        }
    }
}
