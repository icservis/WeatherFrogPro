import Foundation
#if os(iOS)
import BackgroundTasks
#endif

/// Wakes the app about once an hour to look at the weather.
@MainActor
protocol BackgroundRefresh: AnyObject {
    /// Asks for the next run. Asking again while one is waiting does no harm.
    func askForNext()
    func stop()
}

enum BackgroundCheck {
    /// Also in Info.plist, under BGTaskSchedulerPermittedIdentifiers.
    nonisolated static let identifier = "com.ic-servis.WeatherFrogPro.refresh"
    nonisolated static let interval: TimeInterval = 60 * 60
    /// iOS gives a run up to 30 seconds.
    nonisolated static let limit: Duration = .seconds(25)

    /// Returns when the work is done, when the time is up or when the caller is cancelled, which is how
    /// the system says that it wants the time back. It does not wait for work that ignores being cancelled,
    /// as a request to the weather service does.
    @MainActor
    static func run(within limit: Duration, _ work: @escaping @MainActor () async -> Void) async {
        let (isOver, over) = AsyncStream.makeStream(of: Void.self)
        let job = Task {
            await work()
            over.finish()
        }
        let timer = Task {
            try? await Task.sleep(for: limit)
            over.finish()
        }
        for await _ in isOver {}
        job.cancel()
        timer.cancel()
    }
}

#if os(iOS)
/// The run itself arrives through the scene's `backgroundTask(.appRefresh(BackgroundCheck.identifier))`.
@MainActor
final class SystemRefresh: BackgroundRefresh {
    func askForNext() {
        let request = BGAppRefreshTaskRequest(identifier: BackgroundCheck.identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: BackgroundCheck.interval)
        // Refused in the Simulator and when the person switched background refresh off. Alerts then
        // come only from the forecasts that arrive while the app is open.
        try? BGTaskScheduler.shared.submit(request)
    }

    func stop() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: BackgroundCheck.identifier)
    }
}
#else
/// Runs only while the app does, also with all its windows closed.
@MainActor
final class SystemRefresh: BackgroundRefresh {
    /// Set by the model.
    var run: (@MainActor () async -> Void)?
    private var activity: NSBackgroundActivityScheduler?

    func askForNext() {
        guard activity == nil else { return }
        let activity = NSBackgroundActivityScheduler(identifier: BackgroundCheck.identifier)
        activity.repeats = true
        activity.interval = BackgroundCheck.interval
        activity.tolerance = BackgroundCheck.interval / 6
        // Called on a queue of the system's.
        activity.schedule { @Sendable [weak self] completion in
            Task { @MainActor in
                await self?.run?()
                completion(.finished)
            }
        }
        self.activity = activity
    }

    func stop() {
        activity?.invalidate()
        activity = nil
    }
}
#endif
