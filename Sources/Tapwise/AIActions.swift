import AppKit
import ScreenCaptureKit
import Vision
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple Intelligence actions using the on-device model (macOS 26 or later).
enum AIActions {
    static var unavailableReason: String? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return nil
            case .unavailable(.appleIntelligenceNotEnabled): return "Turn on Apple Intelligence in System Settings."
            case .unavailable(.deviceNotEligible): return "This Mac doesn't support Apple Intelligence."
            case .unavailable(.modelNotReady): return "Apple Intelligence is still downloading. Try again soon."
            default: return "Apple Intelligence isn't available right now."
            }
        }
        #endif
        return "Apple Intelligence needs macOS 26 or later."
    }

    static func respond(instructions: String, prompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: instructions)
            return try await session.respond(to: prompt).content
        }
        #endif
        throw NSError(domain: "Tapwise", code: 1, userInfo: [NSLocalizedDescriptionKey: unavailableReason ?? "Unavailable"])
    }

    // MARK: Actions

    static func summarizeScreen() {
        let panel = ResultPanel.show(title: "Screen summary", symbol: "text.viewfinder")
        if let reason = unavailableReason { panel.fail(reason); return }
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()
            panel.fail("Allow Screen Recording for Tapwise in System Settings → Privacy & Security, then try again.")
            return
        }
        Task {
            do {
                let text = try await screenText()
                guard text.count > 20 else { await MainActor.run { panel.fail("There isn't enough text on screen to summarize.") }; return }
                let reply = try await respond(
                    instructions: "You summarize what is on a person's screen. Write 3 to 5 short bullet points covering the main content. Ignore menus, toolbars, and window chrome.",
                    prompt: "Text read from my screen:\n\n" + String(text.prefix(6000)))
                await MainActor.run { panel.finish(reply) }
            } catch {
                await MainActor.run { panel.fail(error.localizedDescription) }
            }
        }
    }

    static func translateSelection(to language: String) {
        withSelection(title: "Translation · \(language)", symbol: "translate") { text in
            try await respond(instructions: "Translate the user's text into \(language). Reply with only the translation, keeping the original formatting.",
                              prompt: text)
        }
    }

    static func proofreadSelection() {
        withSelection(title: "Proofread", symbol: "text.badge.checkmark") { text in
            try await respond(instructions: "Correct spelling, grammar, and punctuation in the user's text. Keep the meaning, tone, and formatting. Reply with only the corrected text.",
                              prompt: text)
        }
    }

    private static func withSelection(title: String, symbol: String, work: @escaping (String) async throws -> String) {
        Selection.read { text in
            let panel = ResultPanel.show(title: title, symbol: symbol)
            if let reason = unavailableReason { panel.fail(reason); return }
            guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                panel.fail("Select some text first, then tap again."); return
            }
            panel.canReplace = true
            Task {
                do {
                    let reply = try await work(String(text.prefix(4000)))
                    await MainActor.run { panel.finish(reply) }
                } catch {
                    await MainActor.run { panel.fail(error.localizedDescription) }
                }
            }
        }
    }

    // MARK: Screen text

    private static func screenText() async throws -> String {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let displayID = (screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
        guard let display = content.displays.first(where: { $0.displayID == displayID }) ?? content.displays.first else {
            throw NSError(domain: "Tapwise", code: 2, userInfo: [NSLocalizedDescriptionKey: "No display to capture."])
        }
        let ownWindows = content.windows.filter { $0.owningApplication?.bundleIdentifier == Bundle.main.bundleIdentifier }
        let filter = SCContentFilter(display: display, excludingWindows: ownWindows)
        let config = SCStreamConfiguration()
        let scale = Int(screen?.backingScaleFactor ?? 2)
        config.width = display.width * scale
        config.height = display.height * scale
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: image).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
    }
}
