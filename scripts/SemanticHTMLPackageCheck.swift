import Foundation
import CryptoKit
import ImageIO

private func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
}

private func sha256(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

@main
private enum SemanticHTMLPackageCheck {
    static func main() throws {
        if CommandLine.arguments.count == 3 {
            let source = URL(fileURLWithPath: CommandLine.arguments[1])
            let output = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
            let document = try JSONDecoder().decode(Document.self, from: Data(contentsOf: source))
            try HandoffPackageWriter(document: document, sourceURL: source).write(to: output)
            let css = try String(contentsOf: output.appendingPathComponent("html/styles.css"),
                                 encoding: .utf8)
            require(!css.contains(" / 1;"), "real-document CSS contains an unclosed rgb()")
            let htmlFiles = try FileManager.default.contentsOfDirectory(
                at: output.appendingPathComponent("html"),
                includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "html" }
            require(htmlFiles.count == document.allArtboards.count,
                    "real-document artboard page count mismatch")
            print("ok: real document smoke export (\(document.allArtboards.count) artboard page(s), \(css.utf8.count) CSS bytes)")
            return
        }
        guard CommandLine.arguments.count == 2 else {
            fputs("usage: semantic-html-package-check OUTPUT.exph [or SOURCE.design OUTPUT.exph]\n", stderr)
            exit(2)
        }

        let document = Fixture.document()
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let generatedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let writer = HandoffPackageWriter(
            document: document,
            sourceURL: URL(fileURLWithPath: "/fixture/Handoff.design"),
            generatedAt: generatedAt
        )
        try writer.write(to: output)
        var notesDocument = document
        notesDocument.artboards[0].notes = """
        Checklist **heading**
        [ ] Pending
        [x] Complete
        [X] Uppercase
        - [ ] Already a task
        ```text
        [ ] literal code
        ```
            [x] indented code
        """
        let notesOutput = output.deletingLastPathComponent().appendingPathComponent("Notes Fixture.exph")
        try HandoffPackageWriter(document: notesDocument, sourceURL: nil, generatedAt: generatedAt).write(to: notesOutput)
        let orientation = try String(contentsOf: notesOutput.appendingPathComponent("README.llm.md"), encoding: .utf8)
        require(orientation.contains("> - [ ] Pending"), "bare notes checkbox must export as a GFM task list")
        require(orientation.contains("> - [x] Complete") && orientation.contains("> - [X] Uppercase"), "checked task states preserved")
        require(orientation.contains("> - [ ] Already a task") && !orientation.contains("- - [ ]"), "existing tasks are not double-prefixed")
        require(orientation.contains("> [ ] literal code") && orientation.contains(">     [x] indented code"), "code samples untouched")
        require(notesDocument.artboards[0].notes.contains("\n[ ] Pending"), "export does not rewrite saved notes")
        print("ok: GFM notes task lists, checked states, existing tasks, code samples, unchanged saved notes")

        let pageName = SemanticHTMLIdentity.artboardFilename(
            name: document.artboards[0].name, id: Fixture.artboardID)
        let expected = [
            "design.json", "tokens.json", "manifest.json", "README.llm.md",
            "html/styles.css", "html/\(pageName)"
        ]
        for path in expected {
            require(FileManager.default.fileExists(atPath: output.appendingPathComponent(path).path),
                    "missing package file \(path)")
        }

        let repeatOutput = output.deletingLastPathComponent()
            .appendingPathComponent(output.lastPathComponent + "-repeat", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: repeatOutput) }
        try writer.write(to: repeatOutput)
        for path in expected {
            let first = try Data(contentsOf: output.appendingPathComponent(path))
            let second = try Data(contentsOf: repeatOutput.appendingPathComponent(path))
            require(first == second, "fixed-input export is not deterministic for \(path)")
        }

        let manifestData = try Data(contentsOf: output.appendingPathComponent("manifest.json"))
        guard let manifest = try JSONSerialization.jsonObject(with: manifestData) as? [String: Any],
              let entries = manifest["entries"] as? [[String: Any]],
              let summary = manifest["summary"] as? [String: Any] else {
            require(false, "manifest shape is invalid"); return
        }
        require(entries.count == 5, "manifest does not list every non-manifest package file")
        require(summary["semanticHTMLPages"] as? Int == 1, "HTML page count mismatch")
        let emittedCount = summary["semanticHTMLNodes"] as? Int
        require(emittedCount == 15, "emitted HTML node count mismatch: \(emittedCount.map(String.init) ?? "missing")")
        require(summary["semanticHTMLOmittedWallNodes"] as? Int == 1,
                "wall omission count mismatch")

        for entry in entries {
            guard let path = entry["path"] as? String,
                  let bytes = entry["bytes"] as? Int,
                  let digest = entry["sha256"] as? String else {
                require(false, "manifest entry is incomplete"); return
            }
            let data = try Data(contentsOf: output.appendingPathComponent(path))
            require(data.count == bytes, "byte count mismatch for \(path)")
            require(sha256(data) == digest, "SHA-256 mismatch for \(path)")
        }

        let html = try String(contentsOf: output.appendingPathComponent("html/\(pageName)"),
                              encoding: .utf8)
        let css = try String(contentsOf: output.appendingPathComponent("html/styles.css"),
                             encoding: .utf8)
        let readme = try String(contentsOf: output.appendingPathComponent("README.llm.md"),
                                encoding: .utf8)

        // Fixed-input golden digests make intentional exporter changes visible.
        // Update these only after reviewing the complete generated artifacts.
        require(sha256(Data(css.utf8)) == "974ec908be2368343d87fd71704bc11c0907f96c293a23ce99ecbc2ebf2e0b88",
                "semantic stylesheet no longer matches the reviewed golden")
        require(sha256(Data(html.utf8)) == "bdbe933a027de5c815fa23bbe36b2b0ffc8cebc5dd2d0638d9ba36765a5a07ad",
                "semantic HTML page no longer matches the reviewed golden")
        // Re-reviewed for Xcode 26.3 / Swift 6.2 before v2.4. Foundation's
        // deterministic JSON key ordering changed the manifest bytes while all
        // entry digests, HTML, CSS, README, fidelity rows, and counts stayed
        // byte-for-byte correct.
        // Re-minted again 2026-09-23 for BUG-062: BUG-065 had left this
        // fixture source un-compilable (a bare `RGBAColor` passed where stroke
        // became a `Paint`), so the check had not run since that commit. The
        // first re-run showed the same class of drift — manifest bytes only,
        // while every embedded digest above still matches — verified by
        // generating from pre-BUG-062 code and comparing bytes.
        // Re-reviewed 2026-10-18 after FEAT-071: two fixture component sources
        // now encode hasExplicitBounds=false. Comparing complete packages with
        // the pre-FEAT-071 Document model isolates those two fields (+70 design
        // bytes) and their manifest entry size/hash. HTML, CSS, tokens, README
        // and all other manifest fields are byte-identical. No assertion removed.
        require(sha256(manifestData) == "6400d6b5497b40951019c65b5c80a4d1305e40c59a30d506fdd8dcfc3c3014ba",
                "handoff manifest no longer matches the reviewed golden")
        require(sha256(Data(readme.utf8)) == "0aca4002dc6c9c9e57c4b9b5bf9f922c3ed8c79b3b20331698a967cdcff8637f",
                "handoff README no longer matches the reviewed golden")

        require(html.contains("<!doctype html>"), "page is not a standalone HTML document")
        require(html.contains("<html lang=\"und\">"),
                "page does not honestly declare its undetermined language")
        require(html.contains("href=\"styles.css\""), "page does not link shared CSS")
        require(html.contains("Test <markup> & comment — safety- "),
                "artboard note comment was not safely preserved")
        require(!html.contains("comment -- safety"), "unsafe comment delimiter survived")
        require(html.contains("data-exp-id=\"\(Fixture.freeNodeID.uuidString.lowercased())\""),
                "ordinary node identity is missing")
        require(!html.contains(Fixture.wallNodeID.uuidString.lowercased()),
                "wall-only node leaked into an artboard page")

        let firstResolvedID = SemanticHTMLIdentity.nodeDOMID(Fixture.labelID,
                                                              instanceID: Fixture.instanceID)
        let secondResolvedID = SemanticHTMLIdentity.nodeDOMID(Fixture.labelID,
                                                               instanceID: Fixture.secondInstanceID)
        require(firstResolvedID != secondResolvedID, "resolved instance ids collide")
        require(html.contains("id=\"\(firstResolvedID)\""), "first resolved child id missing")
        require(html.contains("id=\"\(secondResolvedID)\""), "second resolved child id missing")
        require(html.contains("<button") && html.contains("type=\"button\""),
                "button component did not use a native host")
        guard let buttonStart = html.range(of: "<button"),
              let buttonEnd = html.range(of: "</button>", range: buttonStart.upperBound..<html.endIndex) else {
            require(false, "button component markup is incomplete"); return
        }
        let buttonMarkup = String(html[buttonStart.lowerBound..<buttonEnd.upperBound])
        require(!buttonMarkup.contains("<div") && !buttonMarkup.contains("<p ")
                    && !buttonMarkup.contains("<h1 ") && !buttonMarkup.contains("<h2 ")
                    && !buttonMarkup.contains("<h3 "),
                "native button contains non-phrasing visual markup")
        require(html.contains("aria-labelledby=\"\(firstResolvedID)\""),
                "component accessible-name relationship is missing")
        let describedTarget = SemanticHTMLIdentity.nodeDOMID(Fixture.descriptionID,
                                                               instanceID: Fixture.instanceID)
        require(html.contains("aria-describedby=\"\(describedTarget)\""),
                "typed relationship did not resolve inside the instance")
        require(html.contains("data-state=\"menu open\""),
                "active custom state is not represented")
        require(html.contains("role=\"heading\""),
                "explicit heading role is missing")
        require(html.contains("role=\"heading\" aria-level=\"2\""),
                "heading component did not resolve its authored level")
        require(html.contains("<p ") && html.contains(">First</span></p>"),
                "paragraph content role did not emit a native p element")
        require(html.contains("<h3 ") && html.contains(">Second</span></h3>"),
                "heading content role did not emit a native h3 element")
        require(!html.contains("<h2 id=\"(SemanticHTMLIdentity.nodeDOMID(Fixture.headingLabelID, instanceID: Fixture.headingInstanceID))\""),
                "heading component emitted a duplicate nested native heading")
        require(html.contains("class=\"exp-node exp-text type-button-label\""),
                "exact text style match did not emit its reusable class")
        require(!html.lowercased().contains("<script"), "semantic export generated JavaScript")
        require(html.contains("class=\"exp-path-svg\""),
                "vector path did not emit inline SVG geometry")
        require(html.contains("<path class=\"exp-path-shape\" d=\"M 0 80 C"),
                "vector path data is missing or flattened")

        let secondPosition = html.range(of: Fixture.secondInstanceID.uuidString.lowercased())?.lowerBound
        let firstPosition = html.range(of: Fixture.instanceID.uuidString.lowercased())?.lowerBound
        let freePosition = html.range(of: Fixture.freeNodeID.uuidString.lowercased())?.lowerBound
        require(secondPosition != nil && firstPosition != nil && freePosition != nil,
                "fixture nodes missing from DOM")
        require(secondPosition! < firstPosition! && firstPosition! < freePosition!,
                "DOM reading order is not frontmost-first")
        let autoFirstPosition = html.range(of: ">First</span>")?.lowerBound
        let autoSecondPosition = html.range(of: ">Second</span>")?.lowerBound
        require(autoFirstPosition != nil && autoSecondPosition != nil
                    && autoFirstPosition! < autoSecondPosition!,
                "auto-layout DOM order does not follow the visual primary axis")

        require(css.contains("#\(SemanticHTMLIdentity.artboardDOMID(Fixture.artboardID))"),
                "artboard CSS rule missing")
        require(css.contains("left: 64px;"), "absolute geometry missing")
        require(css.contains("rgb(255 255 255 / 1);"), "generated rgb() is not syntactically closed")
        require(css.contains("linear-gradient(180deg"),
                "EXP’s 90-degree gradient was not converted to CSS coordinates")
        require(css.contains("--action: #1F59D1;"),
                "Design Language color custom property is missing")
        require(css.contains("var(--action, rgb(31 89 209 / 1))"),
                "exact paint match did not retain its token with a literal fallback")
        require(css.contains(".type-button-label {"),
                "Design Language type-style class is missing")
        let autoGroupDOMID = SemanticHTMLIdentity.nodeDOMID(Fixture.autoGroupID)
        require(css.contains("#\(autoGroupDOMID) {\n  left: 80px;\n  top: 220px;\n  width: 172px;\n  height: 24px;\n  z-index: 2;\n  display: flex;\n  flex-direction: row;\n  justify-content: flex-start;\n  gap: 12px;\n  align-items: center;"),
                "managed row did not map to flexbox")
        let autoFirstDOMID = SemanticHTMLIdentity.nodeDOMID(Fixture.autoFirstID)
        require(css.contains("#\(autoFirstDOMID) {\n  position: relative;"),
                "auto-layout child did not become a flex item")
        let vectorDOMID = SemanticHTMLIdentity.nodeDOMID(Fixture.vectorPathID)
        require(!css.contains("#\(vectorDOMID) {\n  left: 500px;\n  top: 80px;\n  width: 120px;\n  height: 100px;\n  z-index: 5;\n  background:"),
                "vector path regressed to a rectangular CSS background")
        require(css.contains("\\22 "), "font name was not CSS-string escaped")
        require(!css.contains("Fixture Sans\"; } body"), "raw CSS injection text survived")
        require(css.contains("#\(Fixture.instanceID.uuidString.lowercased()):hover") == false,
                "state selector lost the EXP DOM-id prefix")
        let instanceDOMID = SemanticHTMLIdentity.nodeDOMID(Fixture.instanceID)
        require(css.contains("#\(instanceDOMID):hover"), "hover state selector is missing")
        let secondDOMID = SemanticHTMLIdentity.nodeDOMID(Fixture.secondInstanceID)
        require(css.contains("#\(secondDOMID)[data-state=\"menu open\"]"),
                "custom data-state selector is missing")
        require(css.contains(".exp-instance:focus-visible")
                    && css.contains("@media (prefers-contrast: more)"),
                "keyboard focus or increased-contrast CSS is missing")
        require(readme.contains("html/\(pageName)"), "README lacks HTML entry point")
        require(readme.contains("> Test <markup> & comment -- safety-"),
                "README does not include the full artboard note")
        require(!readme.contains("**headingLevel**"),
                "README still reports a heading level that was explicitly authored")
        require(readme.contains("1 wall-only node(s) were omitted"),
                "README lacks wall omission disclosure")
        guard let fidelity = manifest["fidelity"] as? [String: Any],
              let semanticIssues = fidelity["semanticHTMLRequirements"] as? [[String: Any]] else {
            require(false, "manifest lacks structured semantic requirements"); return
        }
        require(!semanticIssues.contains { $0["requirement"] as? String == "headingLevel" },
                "manifest still reports a heading level that was explicitly authored")
        require(semanticIssues.contains {
            $0["category"] as? String == "semanticRequirement"
                && $0["requirement"] as? String == "unresolvedRelationship"
        }, "broken relationship was not reported structurally")
        let effectIssues = semanticIssues.filter {
            $0["category"] as? String == "visualFallback"
                && $0["requirement"] as? String == "unsupportedEffect"
        }
        require(effectIssues.count == 3,
                "enabled unsupported effects were not reported for every exported instance")
        let effectInstances = Set(effectIssues.compactMap { $0["instanceID"] as? String })
        require(effectInstances == Set([
            Fixture.instanceID.uuidString.uppercased(),
            Fixture.secondInstanceID.uuidString.uppercased()
        ]), "component effect fallbacks lack instance-qualified identity")
        require(readme.contains("Visual fallback") && readme.contains("**unsupportedEffect**"),
                "README does not surface visual fallbacks")

        let rolesDocument = Fixture.allRolesDocument()
        let rolesBundle = SemanticHTMLExporter(document: rolesDocument).makeBundle()
        guard let rolesArtifact = rolesBundle.artifacts.first(where: { $0.mediaType == "text/html" }) else {
            require(false, "all-roles smoke export produced no HTML"); return
        }
        let rolesHTML = String(decoding: rolesArtifact.data, as: UTF8.self)
        require(rolesBundle.emittedNodeCount == AriaRole.allCases.count * 2,
                "all-roles smoke export lost nodes")
        for role in AriaRole.allCases {
            require(rolesHTML.contains("data-exp-name=\"Role smoke: \(role.rawValue)\""),
                    "all-roles export omitted \(role.rawValue)")
            let mapping = role.semanticHTMLMapping
            if let explicitRole = mapping.explicitRole {
                require(rolesHTML.contains("role=\"\(explicitRole.rawValue)\""),
                        "all-roles export omitted explicit \(explicitRole.rawValue) role")
            } else {
                require(rolesHTML.contains("<\(mapping.tag)"),
                        "all-roles export omitted native \(mapping.tag) host")
            }
        }

        // BUG-018 — nested landmarks keep the role the designer authored.
        let nestedDocument = Fixture.nestedLandmarksDocument()
        let nestedBundle = SemanticHTMLExporter(document: nestedDocument).makeBundle()
        guard let nestedArtifact = nestedBundle.artifacts.first(where: { $0.mediaType == "text/html" }) else {
            require(false, "nested-landmark export produced no HTML"); return
        }
        let nestedHTML = String(decoding: nestedArtifact.data, as: UTF8.self)
        func occurrences(_ needle: String, in haystack: String) -> Int {
            haystack.components(separatedBy: needle).count - 1
        }
        // Inside a `region` (→ <section>, sectioning content) each of the three
        // rescoped landmarks must state its role explicitly, or HTML-AAM
        // computes sectionheader / sectionfooter / generic instead.
        for role in ["banner", "contentinfo", "complementary"] {
            require(occurrences("role=\"\(role)\"", in: nestedHTML) == 1,
                    "nested \(role) did not emit exactly one explicit role "
                    + "(BUG-018: expected 1 inside the region host, 0 inside the toolbar host)")
        }
        // And the negative: the banner inside a `toolbar` (→ <div>) is still
        // scoped to body, so a second role="banner" would be the redundant
        // attribute ARIA in HTML calls NOT RECOMMENDED.
        require(occurrences("<header", in: nestedHTML) == 2,
                "nested-landmark fixture should export two <header> hosts")

        // BUG-062 — the mask group references an SVG clip path built from the
        // same silhouette as the raster and SVG exports.
        let maskDocument = Fixture.maskGroupDocument()
        let maskBundle = SemanticHTMLExporter(document: maskDocument).makeBundle()
        guard let maskHTMLArtifact = maskBundle.artifacts.first(where: { $0.mediaType == "text/html" }),
              let maskCSSArtifact = maskBundle.artifacts.first(where: { $0.mediaType == "text/css" }) else {
            require(false, "mask export produced no HTML/CSS"); return
        }
        let maskHTML = String(decoding: maskHTMLArtifact.data, as: UTF8.self)
        let maskCSS = String(decoding: maskCSSArtifact.data, as: UTF8.self)
        func maskRule(_ nodeUUID: String) -> Substring? {
            let selector = "#" + SemanticHTMLIdentity.nodeDOMID(Fixture.id(nodeUUID), chain: [])
            guard let start = maskCSS.range(of: selector + " {"),
                  let end = maskCSS.range(of: "\n}", range: start.upperBound..<maskCSS.endIndex) else {
                return nil
            }
            return maskCSS[start.lowerBound..<end.upperBound]
        }
        func maskPath(for rule: Substring?) -> Substring? {
            guard let rule, let reference = rule.range(of: "clip-path: url(#"),
                  let endID = rule[reference.upperBound...].firstIndex(of: ")") else { return nil }
            let id = rule[reference.upperBound..<endID]
            let opening = "<clipPath id=\"\(id)\" clipPathUnits=\"userSpaceOnUse\"><path d=\""
            guard let definition = maskHTML.range(of: opening),
                  let endPath = maskHTML[definition.upperBound...].firstIndex(of: "\"") else { return nil }
            return maskHTML[definition.upperBound..<endPath]
        }

        // The diamond's four vertices, in the GROUP's local space — the exact
        // string proves the clip is the authored silhouette (not the bounds
        // rectangle, not artboard-absolute coordinates, not y-flipped). The
        // trailing `M 60 0` is NSBezierPath→CGPath's empty final move-to after
        // the close — the same bytes the SVG half emits, kept identical by
        // design (one serializer, no drift).
        let diamond = maskRule("00000000-0000-0000-0000-000000000111")
        require(maskPath(for: diamond) == "M 60 0 L 120 60 L 60 120 L 0 60 Z M 60 0",
                "diamond mask group does not reference its exact SVG silhouette")
        require(diamond?.contains("overflow") == false,
                "mask group still falls back to rectangular overflow clipping")
        // The text mask cannot contribute an outline, so the shared helper's
        // bounds-rectangle fallback is the clip — asserted verbatim so a
        // coordinate-space regression cannot hide behind a contains-check.
        let textMask = maskRule("00000000-0000-0000-0000-000000000121")
        require(maskPath(for: textMask) == "M 0 20 L 160 20 L 160 100 L 0 100 Z",
                "text mask group does not clip to the layer's bounds rectangle")
        // The ellipse mask contributes curves; the auto-padding background
        // shares the same element here (the drift the fidelity report states).
        let padded = maskRule("00000000-0000-0000-0000-000000000131")
        require(maskPath(for: padded)?.contains(" C ") == true,
                "ellipse mask silhouette lost its curves")
        require(padded?.contains("background:") == true,
                "padded mask group lost its background box")

        // Mask shapes are not elements: no HTML node, no CSS rule.
        for shapeUUID in ["00000000-0000-0000-0000-000000000112",
                          "00000000-0000-0000-0000-000000000122",
                          "00000000-0000-0000-0000-000000000132"] {
            require(!maskHTML.contains("data-exp-id=\"\(Fixture.id(shapeUUID).uuidString.lowercased())\""),
                    "mask shape leaked into the DOM as an element")
            require(maskRule(shapeUUID) == nil, "mask shape earned a CSS rule with no element")
        }
        // The masked content and the ORPHANED mask flag stay ordinary layers.
        for contentUUID in ["00000000-0000-0000-0000-000000000113",
                            "00000000-0000-0000-0000-000000000123",
                            "00000000-0000-0000-0000-000000000133",
                            "00000000-0000-0000-0000-000000000141"] {
            require(maskHTML.contains("data-exp-id=\"\(Fixture.id(contentUUID).uuidString.lowercased())\""),
                    "content layer went missing from the mask export")
        }
        require(maskBundle.emittedNodeCount == 7,
                "mask export emitted \(maskBundle.emittedNodeCount) nodes, expected 7 (3 groups + 3 contents + orphan)")

        // Fidelity: exact silhouettes, the disclosed bounds fallback, the
        // orphan flag, the auto-padding drift, and the relationship that can
        // no longer resolve to an element which no longer exists.
        let maskShapeIssues = maskBundle.fidelityIssues.filter { $0.requirement == "maskShape" }
        require(maskShapeIssues.count == 4,
                "expected 4 maskShape fidelity entries (2 exact, 1 bounds, 1 orphan), got \(maskShapeIssues.count)")
        require(maskShapeIssues.filter { $0.detail.contains("exact outline") }.count == 2,
                "exact mask silhouettes were not reported as exact")
        require(maskShapeIssues.filter { $0.detail.contains("bounds rectangle") }.count == 1,
                "the text mask's bounds-rectangle fallback was not disclosed")
        require(maskShapeIssues.filter { $0.detail.contains("outside any mask group") }.count == 1,
                "the orphaned mask flag was not reported")
        require(maskBundle.fidelityIssues.contains { $0.requirement == "maskAutoPadding" },
                "the auto-padding mask divergence was not reported")
        require(maskBundle.fidelityIssues.contains { $0.requirement == "unresolvedRelationship" },
                "a relationship aimed at a mask shape must be reported unresolvable, not dangle")

        let codePen = try CodePenPrefillExporter(document: document)
            .makePackage(artboardID: Fixture.artboardID)
        guard let codePenPayload = try JSONSerialization.jsonObject(
            with: codePen.payloadJSON) as? [String: Any],
              let codePenHTML = codePenPayload["html"] as? String,
              let codePenCSS = codePenPayload["css"] as? String,
              let codePenJS = codePenPayload["js"] as? String else {
            require(false, "CodePen prefill payload is not valid JSON"); return
        }
        require(codePenPayload["title"] as? String == document.artboards[0].name,
                "CodePen prefill should name the selected artboard")
        require(Set(codePenPayload.keys) == Set([
                    "title", "description", "layout",
                    "html", "html_pre_processor",
                    "css", "css_pre_processor",
                    "js", "js_pre_processor"
                ]),
                "CodePen prefill should contain only the current documented fields")
        require(!codePenHTML.contains("<!doctype html>")
                && !codePenHTML.contains("<head>")
                && !codePenHTML.contains("href=\"styles.css\"")
                && codePenHTML.contains("class=\"exp-artboard\""),
                "CodePen should receive the semantic body fragment without a nested document or package-relative stylesheet link")
        require(codePenCSS == css && codePenJS.isEmpty,
                "CodePen should receive the reviewed semantic CSS and no unproven JavaScript")
        let launcher = String(decoding: codePen.launcherHTML, as: UTF8.self)
        require(launcher.contains(CodePenPrefillExporter.endpoint.absoluteString)
                && launcher.contains("name=\"data\"")
                && launcher.contains("target=\"_blank\"")
                && launcher.contains("&quot;"),
                "the local CodePen review page should contain an escaped form POST")
        require(launcher.contains("nothing is transmitted") == false
                && launcher.contains("only after you press the button"),
                "the CodePen review page should state the transmission boundary plainly")

        let imageBoard = Artboard(name: "Image-heavy", frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let image = ImageContent(data: Data(repeating: 0, count: 1_600_000),
                                 naturalSize: CGSize(width: 50, height: 50))
        let first = Node(name: "First image", frame: CGRect(x: 0, y: 0, width: 50, height: 50),
                         content: .image(image))
        var second = Node(name: "Second image", frame: CGRect(x: 200, y: 0, width: 50, height: 50),
                          content: .image(image))
        let wallDocument = Document(artboards: [imageBoard], nodes: [first, second])
        _ = try CodePenPrefillExporter(document: wallDocument).makePackage(artboardID: imageBoard.id)
        second.frame.origin.x = 50
        let imageDocument = Document(artboards: [imageBoard], nodes: [first, second])
        let boundedBundle = SemanticHTMLExporter(document: imageDocument)
            .makeBundle(artboardIDs: [imageBoard.id],
                        imageOutput: .inline(maximumBytes: CodePenPrefillExporter.maximumPayloadBytes))
        require(boundedBundle.artifacts.isEmpty && boundedBundle.inlineImageBytesOverBudget == 4_266_672,
                "the combined base64 size must stop oversized CodePen artifacts")
        do {
            _ = try CodePenPrefillExporter(document: imageDocument).makePackage(artboardID: imageBoard.id)
            require(false, "expected oversized inline images to fail prefill")
        } catch CodePenPrefillError.inlineImagesTooLarge {
            require(CodePenPrefillError.inlineImagesTooLarge.localizedDescription.contains("embedded images"),
                    "the rejection must explain what made the artboard too large")
        }

        // A transparent source shrinks to its placed dimensions for 2×
        // displays, while the editable handoff and opt-out retain its bytes.
        let source = CGContext(data: nil, width: 400, height: 300, bitsPerComponent: 8,
                               bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        source.setFillColor(red: 1, green: 0, blue: 0, alpha: 0.6)
        source.fill(CGRect(x: 80, y: 60, width: 240, height: 180))
        let sourcePNG = NSMutableData()
        let encoder = CGImageDestinationCreateWithData(sourcePNG, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(encoder, source.makeImage()!, nil)
        require(CGImageDestinationFinalize(encoder), "transparent source fixture must encode")
        let transparent = ImageContent(data: sourcePNG as Data,
                                       naturalSize: CGSize(width: 400, height: 300))
        let placed = Node(name: "Transparent image", frame: CGRect(x: 12, y: 17, width: 50, height: 37.5),
                          content: .image(transparent))
        let transparentDocument = Document(artboards: [imageBoard], nodes: [placed])
        let imageExporter = SemanticHTMLExporter(document: transparentDocument)
        let requests = imageExporter.imageRequests()
        let plan = WebExportImages.prepare(requests)
        let webBundle = imageExporter.makeBundle()
        let asset = webBundle.artifacts.first { $0.role == "semantic-image" }!
        let optimized = asset.data
        let webHTML = String(decoding: webBundle.artifacts.first { $0.role == "semantic-html" }!.data, as: UTF8.self)
        let webCSS = String(decoding: webBundle.artifacts.first { $0.role == "semantic-stylesheet" }!.data, as: UTF8.self)
        require(asset.path.hasPrefix("html/assets/transparent-image-")
                && webHTML.contains("<img ")
                && webHTML.contains("src=\"\(asset.path.dropFirst("html/".count))\"")
                && webHTML.contains("alt=\"\""),
                "local code must reference the saved raster with a relative img source")
        require(!webCSS.contains("data:image/") && webCSS.contains("left: 12px")
                && webCSS.contains("top: 17px") && webCSS.contains("object-fit: fill"),
                "local CSS must retain the positioned frame without inline raster data")
        require(plan.imageCount == 1 && plan.resizedCount == 1
                && plan.originalBytes == transparent.data.count && plan.optimizedBytes == optimized.count,
                "the comparison must measure the same image bytes emitted by default")
        require(imageExporter.makeBundle(images: .original).artifacts.first { $0.role == "semantic-image" }?.data
                == transparent.data,
                "original-image mode must preserve the source byte for byte")
        let inlineBudget = ((plan.optimizedBytes + 2) / 3) * 4 - 1
        let smallerPlan = WebExportImages.prepare(requests, codePenLimit: inlineBudget)
        require(smallerPlan.outputScale < plan.outputScale
                && smallerPlan.optimizedInlineBytes <= inlineBudget,
                "the CodePen size budget should choose a smaller image tier")
        let optimizedSource = CGImageSourceCreateWithData(optimized as CFData, nil)!
        let optimizedImage = CGImageSourceCreateImageAtIndex(optimizedSource, 0, nil)!
        require(optimizedImage.width == 100 && optimizedImage.height == 75,
                "the optimized image must fit the 2× placed size")
        let alphaSample = CGContext(data: nil, width: 100, height: 75, bitsPerComponent: 8,
                                    bytesPerRow: 400, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        alphaSample.draw(optimizedImage, in: CGRect(x: 0, y: 0, width: 100, height: 75))
        let pixels = alphaSample.data!.assumingMemoryBound(to: UInt8.self)
        require(pixels[3] == 0 && abs(Int(pixels[37 * 400 + 50 * 4 + 3]) - 153) <= 2,
                "the optimized image must preserve clear and semitransparent pixels")
        let originalSource = output.deletingLastPathComponent().appendingPathComponent("Web Images.exph")
        try HandoffPackageWriter(document: transparentDocument).write(to: originalSource, images: .prepared(plan))
        let retainedDesign = try JSONDecoder().decode(Document.self,
            from: Data(contentsOf: originalSource.appendingPathComponent("design.json")))
        if case .image(let retained) = retainedDesign.nodes[0].content {
            require(retained.data == transparent.data, "editable handoff source retains the original")
        } else {
            require(false, "editable handoff lost the image layer")
        }
        let savedAsset = try Data(contentsOf: originalSource.appendingPathComponent(asset.path))
        require(savedAsset == optimized, "handoff writes the referenced optimized image file")
        var copy = placed
        copy.id = UUID()
        copy.frame.origin.x += 20
        let duplicate = SemanticHTMLExporter(document: Document(artboards: [imageBoard], nodes: [placed, copy]))
        let duplicatePlan = WebExportImages.prepare(duplicate.imageRequests())
        let duplicateBundle = duplicate.makeBundle(images: .prepared(duplicatePlan))
        require(duplicateBundle.artifacts.filter { $0.role == "semantic-image" }.count == 1
                && duplicatePlan.optimizedBytes == optimized.count,
                "two placements of identical pixels must share the saved image and size estimate")
        let maskShape = Node(name: "Ellipse mask", frame: CGRect(x: 18, y: 20, width: 25, height: 24),
                             isMaskShape: true, content: .ellipse(EllipseShape(fill: .solid(.white))))
        var rotatedImage = placed
        rotatedImage.rotation = 12
        let maskGroup = Node(name: "Masked image", frame: CGRect(x: 15, y: 14, width: 65, height: 65),
                             isMask: true, content: .group(children: [maskShape, rotatedImage]))
        let maskedDocument = Document(artboards: [imageBoard], nodes: [maskGroup])
        let maskedOutput = output.deletingLastPathComponent().appendingPathComponent("Masked Image.exph")
        try HandoffPackageWriter(document: maskedDocument).write(to: maskedOutput)
        let maskedFileName = SemanticHTMLIdentity.artboardFilename(name: imageBoard.name, id: imageBoard.id)
        let maskedHTML = try String(contentsOf: maskedOutput.appendingPathComponent("html/\(maskedFileName)"),
                                    encoding: .utf8)
        let maskedCSS = try String(contentsOf: maskedOutput.appendingPathComponent("html/styles.css"),
                                   encoding: .utf8)
        let clipID = "exp-clip-\(imageBoard.id.uuidString.lowercased())-0"
        let groupID = SemanticHTMLIdentity.nodeDOMID(maskGroup.id, chain: [])
        let imageID = SemanticHTMLIdentity.nodeDOMID(rotatedImage.id, chain: [])
        require(maskedHTML.contains("<clipPath id=\"\(clipID)\" clipPathUnits=\"userSpaceOnUse\">")
                && maskedHTML.contains("data-exp-content=\"group\">\n      <img id=\"\(imageID)\"")
                && maskedHTML.contains("src=\"\(asset.path.dropFirst("html/".count))\"")
                && FileManager.default.fileExists(atPath: maskedOutput.appendingPathComponent(asset.path).path),
                "the masked image must remain a file-backed img inside its SVG-clipped group")
        require(maskedCSS.contains("#\(groupID) {")
                && maskedCSS.contains("clip-path: url(#\(clipID))")
                && maskedCSS.contains("transform: rotate(12deg)")
                && !maskedCSS.contains("data:image/"),
                "the mask reference and positioning must stay independent of the raster data")

        let imagePrefill = try CodePenPrefillExporter(document: maskedDocument)
            .makePackage(artboardID: imageBoard.id)
        let prefillFields = try JSONSerialization.jsonObject(with: imagePrefill.payloadJSON) as? [String: String]
        require(prefillFields?["css"]?.contains("data:image/") == true
                && prefillFields?["css"]?.contains("clip-path: path(") == true
                && prefillFields?["html"]?.contains("src=\"assets/") == false,
                "CodePen Prefill must still carry its masked image within the payload")
        print("ok: linked image files preserve SVG masks, positioning, alpha, deduplication, opt-out, and editable originals")

        let mesh = MeshFill(base: .white,points: [MeshPoint(position: CGPoint(x: 0.3,y: 0.4),radius: 0.7,color: .black)])
        let meshBoard = Artboard(name: "Mesh",frame: CGRect(x: 0,y: 0,width: 100,height: 100),background: .mesh(mesh))
        let meshNode = Node(name: "Mesh node",frame: CGRect(x: 5,y: 5,width: 90,height: 90),
            content: .rectangle(RectangleShape(fill: .mesh(mesh),stroke: .mesh(mesh),strokeWidth: 2)))
        let meshDoc = Document(artboards: [meshBoard],nodes: [meshNode])
        let meshBundle = SemanticHTMLExporter(document: meshDoc).makeBundle()
        let meshCSS = meshBundle.artifacts.first { $0.path.hasSuffix(".css") }.flatMap { String(data: $0.data,encoding: .utf8) } ?? ""
        require(meshCSS.contains("radial-gradient(ellipse") && meshCSS.contains("--exp-mesh-v1:"),"Mesh Handoff must include real CSS plus editable metadata")
        require(meshBundle.fidelityIssues.contains { $0.requirement == "meshStroke" },"CSS mesh border fallback must be explicit")
        let tokens = try DesignLanguageIO.exportDesignTokensJSON(DesignLanguage(assets: [DesignAsset(name: "Mesh",value: .mesh(mesh))]))
        require(String(data: tokens,encoding: .utf8)?.contains("exp-mesh-v1") == true,"Mesh token must preserve its actual type")
        require(DesignLanguageIO.parseDesignTokensJSON(tokens)?.assets.first?.value.meshValue == mesh,"EXP custom Mesh token must re-import editable points")
        var ellipseMesh = mesh
        ellipseMesh.points[0].radiusY = 0.18; ellipseMesh.points[0].angle = 33
        var ellipseGradient = GradientFill(kind: .radial)
        ellipseGradient.radial = RadialGradientGeometry(center: CGPoint(x: 0.4,y: 0.6),radius: CGSize(width: 0.7,height: 0.18),angle: 33)
        let ellipseSize = CGSize(width: 90,height: 50)
        for paint in [Paint.mesh(ellipseMesh),Paint.gradient(ellipseGradient)] {
            let ellipseNode = Node(name: "Turned ellipse",frame: CGRect(origin: .zero,size: ellipseSize),content: .rectangle(RectangleShape(fill: paint,strokeWidth: 0)))
            let bundle = SemanticHTMLExporter(document: Document(artboards: [meshBoard],nodes: [ellipseNode])).makeBundle()
            let css = bundle.artifacts.filter { $0.path.hasSuffix(".css") }.map { String(decoding: $0.data,as: UTF8.self) }.joined()
            let expectedCSS = try EllipseCSSBackground(paint: paint,size: ellipseSize).css()
            require(css.contains(expectedCSS),"Handoff CSS must use physical carrier aspect for rotated ellipse vector fallback")
            let language = DesignLanguage(assets: [DesignAsset(name: "Turned ellipse",value: paint)])
            let ellipseTokens = try DesignLanguageIO.exportDesignTokensJSON(language)
            require(DesignLanguageIO.parseDesignTokensJSON(ellipseTokens)?.assets.first?.value == paint,"ellipse paint token retains axes/angle")
            if case .gradient = paint {
                var stale = try JSONSerialization.jsonObject(with: ellipseTokens) as! [String: Any]
                var gradients = stale["gradient"] as! [String: Any]
                let key = gradients.keys.first!; var token = gradients[key] as! [String: Any]
                var stops = token["$value"] as! [[String: Any]]; stops[0]["position"] = 0.125
                token["$value"] = stops; gradients[key] = token; stale["gradient"] = gradients
                let staleData = try JSONSerialization.data(withJSONObject: stale)
                require(DesignLanguageIO.parseDesignTokensJSON(staleData)?.assets.first?.value.gradientValue?.radial == nil,"changed token stops must invalidate radial metadata")
            }
        }
        let radialPath = Node(name: "Turned radial path",frame: CGRect(origin: .zero,size: ellipseSize),content: .path(PathShape(points: [PathPoint(point: .zero),PathPoint(point: CGPoint(x: 90,y: 0)),PathPoint(point: CGPoint(x: 90,y: 50)),PathPoint(point: CGPoint(x: 0,y: 50))],closed: true,fill: .gradient(ellipseGradient),strokeWidth: 0)))
        let radialBundle = SemanticHTMLExporter(document: Document(artboards: [meshBoard],nodes: [radialPath])).makeBundle()
        let radialHTML = radialBundle.artifacts.filter { $0.path.hasSuffix(".html") }.map { String(decoding: $0.data,as: UTF8.self) }.joined()
        require(radialHTML.contains(ellipseGradient.radial!.svgMatrix(in: ellipseSize)),"embedded path SVG must retain rotated radial axes")
        print("ok: rotated ellipse Handoff CSS, embedded SVG and design-token axes/angle")
        let roundedNode = Node(name: "Rounded polygon",frame: CGRect(x: 5,y: 5,width: 90,height: 70),content: .polygon(PolygonShape(sides: 5,cornerRadius: 12)))
        let roundedBundle = SemanticHTMLExporter(document: Document(artboards: [meshBoard],nodes: [roundedNode])).makeBundle()
        let roundedHTML = roundedBundle.artifacts.filter { $0.path.hasSuffix(".html") }.compactMap { String(data: $0.data,encoding: .utf8) }.joined()
        require(roundedHTML.contains("data-exp-content=\"polygon\"") && roundedHTML.contains("<path") && roundedHTML.contains("C"),"rounded polygons need real curved SVG in Handoff")
        print("ok: Mesh CSS/metadata, explicit border fallback and custom token round-trip")
        print("ok: standalone stylesheet + artboard page")
        print("ok: deterministic fixed-input package bytes")
        print("ok: manifest byte counts and SHA-256 hashes")
        print("ok: absolute geometry, reading order, and stable instance identity")
        print("ok: hostile HTML/CSS text escaped and wall omission reported")
        print("ok: all 40 native/ARIA hosts, relationships, states, and fidelity reporting")
        print("ok: nested landmarks keep their authored role (BUG-018)")
        print("ok: mask groups clip via their authored silhouette; mask shapes leave the DOM (BUG-062)")
        print("ok: one-artboard CodePen prefill stays static, bounded, and user-confirmed")
    }
}
