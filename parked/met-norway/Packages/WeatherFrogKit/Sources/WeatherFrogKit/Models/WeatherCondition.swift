/// MET Norway's 41 weather conditions. Raw values are MET's file names, including its two misspellings.
public enum WeatherCondition: String, Sendable, Hashable, CaseIterable {
    case clearSky = "clearsky"
    case fair
    case partlyCloudy = "partlycloudy"
    case cloudy
    case fog

    case lightRain = "lightrain"
    case rain
    case heavyRain = "heavyrain"
    case lightRainAndThunder = "lightrainandthunder"
    case rainAndThunder = "rainandthunder"
    case heavyRainAndThunder = "heavyrainandthunder"
    case lightRainShowers = "lightrainshowers"
    case rainShowers = "rainshowers"
    case heavyRainShowers = "heavyrainshowers"
    case lightRainShowersAndThunder = "lightrainshowersandthunder"
    case rainShowersAndThunder = "rainshowersandthunder"
    case heavyRainShowersAndThunder = "heavyrainshowersandthunder"

    case lightSleet = "lightsleet"
    case sleet
    case heavySleet = "heavysleet"
    case lightSleetAndThunder = "lightsleetandthunder"
    case sleetAndThunder = "sleetandthunder"
    case heavySleetAndThunder = "heavysleetandthunder"
    case lightSleetShowers = "lightsleetshowers"
    case sleetShowers = "sleetshowers"
    case heavySleetShowers = "heavysleetshowers"
    case lightSleetShowersAndThunder = "lightssleetshowersandthunder"
    case sleetShowersAndThunder = "sleetshowersandthunder"
    case heavySleetShowersAndThunder = "heavysleetshowersandthunder"

    case lightSnow = "lightsnow"
    case snow
    case heavySnow = "heavysnow"
    case lightSnowAndThunder = "lightsnowandthunder"
    case snowAndThunder = "snowandthunder"
    case heavySnowAndThunder = "heavysnowandthunder"
    case lightSnowShowers = "lightsnowshowers"
    case snowShowers = "snowshowers"
    case heavySnowShowers = "heavysnowshowers"
    case lightSnowShowersAndThunder = "lightssnowshowersandthunder"
    case snowShowersAndThunder = "snowshowersandthunder"
    case heavySnowShowersAndThunder = "heavysnowshowersandthunder"
}
