// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import Sentry

@MainActor
enum ErrorReports {
    /// The end of the session log that goes with a report. The engine
    /// writes the backtrace of a script error just before the message.
    private static let logTailBytes = 256 * 1024

    private nonisolated static var dsn: String {
        (Bundle.main.object(forInfoDictionaryKey: "EmpoSentryDSN") as? String) ?? ""
    }

    static func apply(enabled: Bool, dsn: String = ErrorReports.dsn) {
        if enabled, !dsn.isEmpty {
            guard !SentrySDK.isEnabled else { return }
            // The SDK sends the freeze of the last launch soon after it
            // starts, and the player can leave Empo again before that.
            let leftAt = UserDefaults.standard.object(forKey: DefaultsKey.lastResignActive) as? Date
            SentrySDK.start { options in
                options.dsn = dsn
                // Sideload tools sign each copy with a new bundle ID, such
                // as sh.mateo.empo.KSUHBJHX67. The SDK puts the bundle ID in
                // the release, so Sentry saw one release for each copy and
                // could not tell an old version from a new one.
                options.releaseName = "sh.mateo.empo@\(AppInfo.version)+\(AppInfo.build)"
                #if DEBUG
                options.environment = "development"
                #endif
                options.attachStacktrace = false
                // Ruby and the engine install their own signal and
                // exception handlers each time a game starts, and Ruby
                // turns a SIGSEGV from a deep recursion into a
                // SystemStackError that the game can rescue (signal.c,
                // sigsegv). A second crash handler would report those
                // as crashes.
                options.enableCrashHandler = false
                // iOS and macOS record the crash outside the app's signal
                // handlers, and give it to the app at a later launch.
                options.experimental.metrickit.enabledDiagnosticReports = [.crash]
                // iOS gives no crash report when the player closes a
                // frozen app. The SDK saves the stacks during a freeze,
                // and sends them at the next launch when Empo ended
                // before the freeze did. Only iOS has this.
                #if os(iOS)
                options.enableAppHangTracking = true
                #else
                options.enableAppHangTracking = false
                #endif
                options.enableAutoSessionTracking = false
                options.enableAutoBreadcrumbTracking = false
                options.enableSwizzling = false
                // close() blocks its thread for up to this time while it
                // waits for the server. The SDK keeps unsent reports on
                // disk, so nothing is lost without the wait.
                options.shutdownTimeInterval = 0
                options.beforeSend = { beforeSend($0, leftAt: leftAt) }
                options.beforeSendLog = beforeSendLog
            }
        } else if SentrySDK.isEnabled {
            SentrySDK.close()
        }
    }

    nonisolated static func beforeSend(_ event: Event, leftAt: Date? = nil) -> Event? {
        guard !isOtherAppCrash(event), !isFreezeThatEnded(event, leftAt: leftAt) else { return nil }
        // Both stay the same for each install: the SDK sets the user to
        // an install ID when no user is set.
        event.user = nil
        event.context?["app"]?["device_app_hash"] = nil
        // A sideload tool can put the player's name in the bundle ID.
        event.context?["app"]?["app_identifier"] = nil
        removeInstallPathsAndThreadNames(event)
        return event
    }

    /// The stacks of a freeze hold the full path of each binary, and the
    /// bundle path holds an ID that stays the same for each install. Ruby
    /// names a thread after the game's file that started it.
    private nonisolated static func removeInstallPathsAndThreadNames(_ event: Event) {
        let threads = event.threads ?? []
        let stacks = threads.map(\.stacktrace) + (event.exceptions ?? []).map(\.stacktrace)
        for frame in stacks.flatMap({ $0?.frames ?? [] }) {
            frame.package = frame.package.map { ($0 as NSString).lastPathComponent }
        }
        for image in event.debugMeta ?? [] {
            image.codeFile = image.codeFile.map { ($0 as NSString).lastPathComponent }
        }
        for thread in threads {
            thread.name = nil
        }
    }

    /// The SDK sets the user of a log to the install ID when no user is set.
    nonisolated static func beforeSendLog(_ log: SentryLog) -> SentryLog? {
        log.attributes["user.id"] = nil
        return log
    }

    private nonisolated static let executables: Set<String> = ["Empo", "GameProcess"]
    private nonisolated static let noBinaryUUID = "00000000-0000-0000-0000-000000000000"

    /// LiveContainer runs other apps inside its own app, so MetricKit
    /// gives Empo their crash reports too. A crash of Empo has one of
    /// Empo's executables in its call stacks. MetricKit can leave out
    /// the name of a binary, and such a report can be Empo's. The SDK
    /// puts a binary that has no UUID in the frames but not in the images.
    /// MetricKit can also leave out both the name and the UUID of a
    /// frame, in the crash of another app too (EMPO-APP-AG), or give it
    /// no name and a UUID of zeros, which the SDK puts in the images
    /// (EMPO-APP-9). A UUID of zeros is of no binary. Such a frame or
    /// image does not count.
    private nonisolated static func isOtherAppCrash(_ event: Event) -> Bool {
        guard event.exceptions?.first?.mechanism?.type == "MXCrashDiagnostic" else { return false }
        let frames = (event.threads ?? []).flatMap { $0.stacktrace?.frames ?? [] }
        let images = (event.debugMeta ?? []).filter { $0.debugID != noBinaryUUID }
        let binaries = images.map(\.codeFile) + frames.compactMap(\.package)
        return !binaries.isEmpty
            && binaries.allSatisfy { binary in binary.map { !executables.contains($0) } ?? false }
    }

    /// The SDK sends a freeze as fatal when Empo ended before the SDK saw
    /// new frames. It sees none after Empo leaves the screen, so it also
    /// does that for a freeze that ended there. Empo learns that it left
    /// only when its main thread runs, so the freeze ended before that.
    /// The SDK counts freezes with short gaps as one, so this also drops
    /// the few where the player left in a gap and Empo froze again.
    private nonisolated static func isFreezeThatEnded(_ event: Event, leftAt: Date?) -> Bool {
        guard event.exceptions?.first?.mechanism?.type == "AppHang" else { return false }
        guard event.level == .fatal else { return true }
        guard let frozeAt = event.timestamp, let leftAt else { return false }
        return leftAt > frozeAt
    }

    /// The game's title and its session log. Nil when debug logs are off.
    typealias Game = (title: String, log: URL)

    static func gameError(_ message: String, game: Game?, saveLoad: SaveLoad?) {
        let report = gameErrorTitle(message).map { "\($0)\n\n\(message)" } ?? message
        send(
            report, level: .error, fingerprint: gameErrorFingerprint(message), game: game, saveLoad: saveLoad)
    }

    /// The engine repaired a broken value in a save, and the game goes
    /// on. The detail is "<file name>: <fault>".
    static func saveRepaired(_ detail: String, game: Game?, saveLoad: SaveLoad?) {
        let fault = saveRepairFault(detail)
        send(
            "The engine repaired a save: \(fault)", level: .warning, fingerprint: ["save-repaired", fault],
            game: game, saveLoad: saveLoad)
    }

    /// A log, not an issue: one game start can call ten of them, and as
    /// issues they used up the month's error limit, so Sentry dropped
    /// the crashes too. The count of logs for each `function` ranks them.
    static func windowsFunctionMissing(_ name: String, game: Game?) {
        guard SentrySDK.isEnabled else { return }
        var attributes = ["function": name]
        attributes["game"] = game?.title
        SentrySDK.logger.info(
            "The game called a Windows function that Empo does not have.", attributes: attributes)
    }

    /// The bundle path holds an ID that stays the same for each install.
    static func coreDidNotOpen(_ framework: String, reason: String) {
        let reason = reason.replacingOccurrences(of: Bundle.main.bundlePath, with: "Empo.app")
        send(
            "\(framework) did not open: \(reason)", level: .error,
            fingerprint: ["core-did-not-open", framework],
            game: nil, saveLoad: nil)
    }

    /// The file name goes: a report holds file names only in the log that
    /// Debug logs adds, and the saves of all players group as one issue
    /// for each fault. A file name can hold ": ", and the fault cannot.
    nonisolated static func saveRepairFault(_ detail: String) -> String {
        detail.range(of: ": ", options: .backwards).map { String(detail[$0.upperBound...]) } ?? detail
    }

    private nonisolated static let exceptionLine = try? NSRegularExpression(
        pattern: #"\A[^:]+: ("# + RescuedRubyError.classNamePattern + #")\z"#)

    /// "Errno::ENOENT" for a line such as "Exception: Errno::ENOENT" or
    /// "Excepción: Errno::ENOENT".
    private nonisolated static func exceptionClass(of line: Substring) -> String? {
        let line = String(line)
        guard
            let match = exceptionLine?.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
            let className = Range(match.range(at: 1), in: line),
            RescuedRubyError.isErrorClass(line[className])
        else { return nil }
        return String(line[className])
    }

    /// Pokémon Essentials writes header lines such as "Game version: 1.2.1"
    /// before the "Exception: TypeError" line, the message line, and the
    /// backtrace. An error in a map event script has a second pair of
    /// lines in the message of a RuntimeError.
    nonisolated static func gameErrorFingerprint(_ message: String) -> [String] {
        let lines = lines(of: message)
        guard let index = errorLineIndex(in: lines) else {
            // The engine's line "Script 'rpg_vxace' line 960: Errno::ENOENT
            // occurred." comes before the message, so "Audio/SE/Cursor1"
            // and "Ice1" land in one issue.
            return ["error", lines.first.map(String.init) ?? ""]
        }
        let frame = lines[(index + 2)...].first {
            $0.range(of: #":[0-9]+:in `"#, options: .regularExpression) != nil
        }
        // The script numbers change between versions of a game, and an
        // object's address changes on each run.
        let error = [lines[index], lines[index + 1], frame].compactMap(\.self)
            .joined(separator: "\n")
            .replacingOccurrences(of: "0x[0-9a-f]+|[0-9]+", with: "0", options: .regularExpression)
        return ["error", error]
    }

    /// Sentry titles a message event by its first line, which is a header
    /// line such as "Game version: 1.2.1". An exception would give the
    /// title, but the SDK then attaches the stacks of Empo's threads.
    nonisolated static func gameErrorTitle(_ message: String) -> String? {
        let lines = lines(of: message)
        guard let index = errorLineIndex(in: lines), let type = exceptionClass(of: lines[index]) else {
            return nil
        }
        let line = lines[index + 1]
        let text = line.range(of: ": ").map { line[$0.upperBound...] } ?? ""
        return text.isEmpty ? type : "\(type): \(text)"
    }

    // Swift reads "\r\n" as one Character, which is not "\n".
    private nonisolated static func lines(of message: String) -> [Substring] {
        message.split(whereSeparator: \.isNewline)
    }

    /// The index of the last "Exception: TypeError" line that a message
    /// line follows.
    private nonisolated static func errorLineIndex(in lines: [Substring]) -> Int? {
        guard var index = lines.firstIndex(where: { exceptionClass(of: $0) != nil }),
            index + 1 < lines.endIndex
        else {
            return nil
        }
        // Not the last pair: `raise RuntimeError` gives the line
        // "Message: RuntimeError".
        while index + 3 < lines.endIndex, exceptionClass(of: lines[index + 2]) != nil { index += 2 }
        return index
    }

    /// Many games rescue a script error and show it with `p`, for
    /// example `p [$!.class, $!.message, $!.backtrace]` in Insurgence's
    /// `Marshal.load`. The engine shows that as a game message, not an
    /// error.
    static func gameMessage(_ message: String, game: Game?, saveLoad: SaveLoad?) {
        guard let error = RescuedRubyError(message) else { return }
        send(message, level: .error, fingerprint: error.fingerprint, game: game, saveLoad: saveLoad)
    }

    /// `detail` is nil when the crash marker of the last launch had no
    /// detail that Empo can read.
    static func gameCrash(game: Game?, saveLoad: SaveLoad?, end: GameCrashEnd, detail: GameCrashDetail?) {
        send(gameCrashEvent(game: game, saveLoad: saveLoad, end: end, detail: detail), game: game)
    }

    static func gameCrashEvent(
        game: Game?, saveLoad: SaveLoad?, end: GameCrashEnd, detail: GameCrashDetail?
    ) -> Event {
        let event = makeEvent(
            "The game crashed.", level: .fatal, fingerprint: ["crash", game?.title ?? ""], game: game,
            saveLoad: saveLoad)
        var tags = event.tags ?? [:]
        switch end {
        case .empo:
            tags["ended_process"] = "empo"
        case .game:
            tags["ended_process"] = "game"
        case .player(let exit):
            tags["ended_process"] = "player"
            switch exit {
            case .signal(let signal): tags["exit"] = "signal \(signal)"
            case .status(let status): tags["exit"] = "status \(status)"
            }
        }
        if let detail {
            tags["runner"] = detail.runner?.rawValue
            tags["thermal_state"] = String(describing: detail.resources.thermalState)
            tags["memory_warning"] = detail.memoryWarning.map { $0 ? "yes" : "no" }
            tags["app_active"] = detail.appActive.map { $0 ? "yes" : "no" }
            tags["ruby_setting"] = detail.ruby?.setting
            tags["ruby_used"] = detail.ruby?.used
            var memory: [String: Any] = [:]
            memory["app_memory_mb"] = detail.resources.appMemoryMB
            memory["free_memory_mb"] = detail.resources.freeMemoryMB
            if !memory.isEmpty {
                event.context = (event.context ?? [:]).merging(["memory": memory]) { $1 }
            }
        }
        event.tags = tags
        return event
    }

    /// A game that was open when Empo went to the background ended
    /// there: iOS, the player, or a crash ended it. A close from the app
    /// switcher can come with no background event, and then it does not
    /// count here.
    static func backgroundEnd(
        _ session: BackgroundSession, endedProcess: BackgroundSession.EndedProcess, game: Game?
    ) {
        guard SentrySDK.isEnabled else { return }
        var attributes = [
            "core": session.core, "runner": session.runner.rawValue, "game_state": session.state.rawValue,
            "ended_process": endedProcess.rawValue,
        ]
        attributes["game"] = game?.title
        SentrySDK.logger.warn("The game ended while Empo was in the background.", attributes: attributes)
    }

    /// `stop` has only the free memory, the memory of the app, and the
    /// thermal state at the stop.
    static func gameRestarted(atTitle: Bool, stop: String, game: Game?) {
        guard SentrySDK.isEnabled else { return }
        var attributes = ["at_title": atTitle ? "yes" : "no", "stop": stop]
        attributes["game"] = game?.title
        SentrySDK.logger.warn(
            "The web content process of the game stopped, and the core started the game again.",
            attributes: attributes)
    }

    /// Apple's count of the times Empo exited in the background in one
    /// day. A report goes only for a day with a memory end, which comes
    /// from iOS. Apple says that a close from the app switcher is a
    /// normal exit (WWDC20 "Why is my app getting killed?").
    static func backgroundExits(memoryLimit: Int, memoryPressure: Int, normal: Int) {
        guard
            SentrySDK.isEnabled,
            let attributes = backgroundExitAttributes(
                memoryLimit: memoryLimit, memoryPressure: memoryPressure, normal: normal)
        else { return }
        SentrySDK.logger.warn("iOS ended Empo in the background to free memory.", attributes: attributes)
    }

    static func backgroundExitAttributes(
        memoryLimit: Int, memoryPressure: Int, normal: Int
    ) -> [String: Int]? {
        guard memoryLimit + memoryPressure > 0 else { return nil }
        return [
            "memory_limit_exits": memoryLimit,
            "memory_pressure_exits": memoryPressure,
            "normal_exits": normal,
        ]
    }

    private static func send(
        _ message: String, level: SentryLevel, fingerprint: [String], game: Game?, saveLoad: SaveLoad?
    ) {
        send(
            makeEvent(message, level: level, fingerprint: fingerprint, game: game, saveLoad: saveLoad),
            game: game)
    }

    private static func makeEvent(
        _ message: String, level: SentryLevel, fingerprint: [String], game: Game?, saveLoad: SaveLoad?
    ) -> Event {
        let now = ContinuousClock.now
        let event = Event(level: level)
        event.message = SentryMessage(formatted: message)
        event.fingerprint = fingerprint
        var tags: [String: String] = [:]
        tags["game"] = game?.title
        if let saveLoad {
            tags[SaveLoad.tagKey] = saveLoad.tag(at: now)
            if let seconds = saveLoad.seconds(at: now) {
                event.context = ["save_load": ["seconds_since_load": seconds]]
            }
        }
        event.tags = tags
        return event
    }

    private static func send(_ event: Event, game: Game?) {
        guard SentrySDK.isEnabled else { return }
        let log = game.flatMap { logTail(of: $0.log) }
        SentrySDK.capture(event: event) { scope in
            if let log {
                scope.addAttachment(Attachment(data: log, filename: "session.log", contentType: "text/plain"))
            }
        }
    }

    private static func logTail(of url: URL) -> Data? {
        guard let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        guard let size = try? file.seekToEnd() else { return nil }
        try? file.seek(toOffset: size > UInt64(logTailBytes) ? size - UInt64(logTailBytes) : 0)
        return try? file.readToEnd()
    }
}

/// When the game last read a save. A report that comes soon
/// after a load can come from a damaged save. Nil in place of a
/// `SaveLoad` means that the core does not report its loads, or that
/// the report is about an earlier launch.
enum SaveLoad: Equatable {
    case never
    case at(ContinuousClock.Instant)

    static let tagKey = "save_loaded"
    static let soon = Duration.seconds(60)

    func tag(at now: ContinuousClock.Instant) -> String {
        switch self {
        case .never: "none"
        case .at(let load): now - load <= Self.soon ? "within_60s" : "over_60s"
        }
    }

    func seconds(at now: ContinuousClock.Instant) -> Int? {
        guard case .at(let load) = self else { return nil }
        return Int((now - load).components.seconds)
    }
}

/// A Ruby error in the text that `p $!` or
/// `p [$!.class, $!.message, ...]` prints.
struct RescuedRubyError: Equatable {
    let className: String
    let message: String

    static let classNamePattern = #"(?:[A-Z]\w*::)*[A-Z]\w*"#
    private static let inspected = try? NSRegularExpression(
        pattern: #"\A#<("# + classNamePattern + #"): (.*)>\z"#, options: .dotMatchesLineSeparators)
    private static let array = try? NSRegularExpression(
        pattern: #"\A\[("# + classNamePattern + #"), "((?:[^"\\]|\\.)*)""#)

    static func isErrorClass(_ name: some StringProtocol) -> Bool {
        name.hasSuffix("Error") || name.hasSuffix("Exception") || name.hasPrefix("Errno::")
    }

    /// An object's address changes on each run, so it stays out.
    var fingerprint: [String] {
        let message = message.replacingOccurrences(
            of: "0x[0-9a-f]+", with: "0x", options: .regularExpression)
        return ["rescued", className, message]
    }

    init(className: String, message: String) {
        self.className = className
        self.message = message
    }

    init?(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let range = NSRange(text.startIndex..., in: text)
        guard
            let match = Self.inspected?.firstMatch(in: text, range: range)
                ?? Self.array?.firstMatch(in: text, range: range),
            let classRange = Range(match.range(at: 1), in: text),
            let messageRange = Range(match.range(at: 2), in: text)
        else { return nil }
        let className = String(text[classRange])
        guard Self.isErrorClass(className) else { return nil }
        self.className = className
        message = String(text[messageRange])
    }
}
