import AppKit

/// Shared before-export review for the code destinations.
enum WebExportImageReview {
    static func present(requests: [WebExportImages.Request], window: NSWindow?,
                        includesDesignSource: Bool = false, codePenLimit: Int? = nil,
                        completion: @escaping (WebExportImages.Mode) -> Void) {
        guard !requests.isEmpty else {
            completion(.original)
            return
        }

        let alert = NSAlert()
        alert.messageText = "Images for Code Export"
        alert.informativeText = "Preparing the image size comparison…"
        let continueButton = alert.addButton(withTitle: "Continue")
        _ = alert.addButton(withTitle: "Cancel")
        continueButton.isEnabled = false

        let originals = NSButton(checkboxWithTitle: "Don’t compress or resize images",
                                 target: nil, action: nil)
        originals.state = .off
        originals.isEnabled = false
        alert.accessoryView = originals

        let worker = Task.detached(priority: .userInitiated) {
            WebExportImages.prepare(requests, codePenLimit: codePenLimit)
        }
        let review = Task { @MainActor in
            let plan = await worker.value
            guard !Task.isCancelled else { return nil as WebExportImages.Plan? }
            alert.informativeText = description(plan, includesDesignSource: includesDesignSource,
                                                codePenLimit: codePenLimit)
            originals.isEnabled = true
            continueButton.isEnabled = true
            alert.layout()
            return plan
        }
        let finish: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .alertFirstButtonReturn else {
                worker.cancel()
                review.cancel()
                return
            }
            Task { @MainActor in
                guard let plan = await review.value else { return }
                completion(originals.state == .on ? .original : .prepared(plan))
            }
        }
        if let window {
            alert.beginSheetModal(for: window, completionHandler: finish)
        } else {
            Task { @MainActor in
                _ = await review.value
                finish(alert.runModal())
            }
        }
    }

    private static func description(_ plan: WebExportImages.Plan, includesDesignSource: Bool,
                                    codePenLimit: Int?) -> String {
        func size(_ bytes: Int) -> String {
            ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        }
        let scale = plan.outputScale.formatted(.percent.precision(.fractionLength(0)))
        let imageCount = plan.imageCount == 1 ? "1 image reference" : "\(plan.imageCount) image references"
        var lines = [
            "Original images  \(size(plan.originalBytes))",
            "Optimized images  \(size(plan.optimizedBytes))",
            "\(plan.resizedCount) of \(imageCount) resized for a \(scale) placed-size target."
        ]
        if includesDesignSource {
            lines.append("The handoff’s design.json includes the original images.")
        }
        if let codePenLimit {
            lines.append("Optimized images embedded in CodePen  \(size(plan.optimizedInlineBytes))")
            lines.append("CodePen handoff allows 4 MiB including embedded images, HTML, and CSS.")
            if plan.optimizedInlineBytes > codePenLimit {
                lines.append("The optimized images alone exceed the handoff limit.")
            }
        }
        return lines.joined(separator: "\n")
    }
}
