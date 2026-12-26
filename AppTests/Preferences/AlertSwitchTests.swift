import Testing

struct AlertSwitchTests {
    private static let place = "For Prague."

    @Test(arguments: [
        (AlertsModel.State.off, false, nil, false),
        // It stays where the finger put it until there is an answer.
        (.asking, true, nil, false),
        (.on, true, place, false),
        (.refused, false, "WeatherFrog is not allowed to send notifications.", true),
    ])
    func eachState(state: AlertsModel.State, isOn: Bool, note: String?, leadsToSettings: Bool) {
        let look = AlertSwitch(state, place: Self.place)
        #expect(look.isOn == isOn)
        #expect(look.note == note)
        #expect(look.leadsToSettings == leadsToSettings)
    }
}
