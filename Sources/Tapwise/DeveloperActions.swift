import AppKit

enum DeveloperActions {
    /// Runs a zsh script as a login shell (so PATH matches Terminal). Shows the first line of output.
    static func runScript(_ script: String, completion: @escaping (ActionRunner.Feedback?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/zsh")
            p.arguments = ["-lc", script]
            let out = Pipe()
            p.standardOutput = out
            p.standardError = out
            var text = ""
            do {
                try p.run()
                let data = out.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            } catch {
                text = error.localizedDescription
            }
            let ok = p.terminationStatus == 0
            let first = text.split(separator: "\n").first.map(String.init)
            let msg = first.map { String($0.prefix(60)) } ?? (ok ? "Script finished" : "Script failed (\(p.terminationStatus))")
            DispatchQueue.main.async {
                completion(.init(symbol: ok ? "terminal.fill" : "exclamationmark.triangle.fill", text: msg))
            }
        }
    }

    static func callWebhook(url: String, method: String, body: String?, completion: @escaping (ActionRunner.Feedback?) -> Void) {
        guard let u = URL(string: url.contains("://") ? url : "https://\(url)") else {
            completion(.init(symbol: "exclamationmark.triangle.fill", text: "Invalid webhook URL")); return
        }
        var req = URLRequest(url: u, timeoutInterval: 15)
        req.httpMethod = method
        if let body, !body.isEmpty, method != "GET" {
            req.httpBody = body.data(using: .utf8)
            let trimmed = body.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") { req.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        }
        URLSession.shared.dataTask(with: req) { _, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode
            DispatchQueue.main.async {
                if let code, (200..<300).contains(code) {
                    completion(.init(symbol: "network", text: "Webhook sent (\(code))"))
                } else {
                    completion(.init(symbol: "exclamationmark.triangle.fill", text: code.map { "Webhook failed (\($0))" } ?? (err?.localizedDescription ?? "Webhook failed")))
                }
            }
        }.resume()
    }

    static func runAlfred(workflow: String, trigger: String, completion: @escaping (ActionRunner.Feedback?) -> Void) {
        func esc(_ s: String) -> String { s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") }
        DispatchQueue.global().async {
            let result = SystemHelpers.appleScript("tell application id \"com.runningwithcrayons.Alfred\" to run trigger \"\(esc(trigger))\" in workflow \"\(esc(workflow))\"")
            DispatchQueue.main.async {
                completion(result == nil ? .init(symbol: "exclamationmark.triangle.fill", text: "Alfred didn't respond")
                                         : .init(symbol: "wand.and.stars", text: "Alfred “\(trigger)”"))
            }
        }
    }
}

/// Reads the selected text in the front app: Accessibility first, then a quick ⌘C.
enum Selection {
    static func read(completion: @escaping (String?) -> Void) {
        let system = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success, let focused {
            var value: CFTypeRef?
            if AXUIElementCopyAttributeValue(focused as! AXUIElement, kAXSelectedTextAttribute as CFString, &value) == .success,
               let text = value as? String, !text.isEmpty {
                completion(text); return
            }
        }
        // Fallback: copy, read, then restore the clipboard.
        let pb = NSPasteboard.general
        let saved = pb.pasteboardItems?.compactMap { item -> NSPasteboardItem? in
            let copy = NSPasteboardItem()
            for t in item.types { if let d = item.data(forType: t) { copy.setData(d, forType: t) } }
            return copy
        } ?? []
        let before = pb.changeCount
        KeySender.press(8 /* C */, .maskCommand)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            let text = pb.changeCount != before ? pb.string(forType: .string) : nil
            if pb.changeCount != before {
                pb.clearContents()
                if !saved.isEmpty { pb.writeObjects(saved) }
            }
            completion(text)
        }
    }

    /// Replaces the selection in the front app by pasting, then restores the clipboard.
    static func replace(with text: String) {
        let pb = NSPasteboard.general
        let previous = pb.string(forType: .string)
        pb.clearContents()
        pb.setString(text, forType: .string)
        KeySender.press(9 /* V */, .maskCommand)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            pb.clearContents()
            if let previous { pb.setString(previous, forType: .string) }
        }
    }
}
