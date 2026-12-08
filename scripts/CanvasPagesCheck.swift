import Foundation
import CoreGraphics

extension TextContent {
    func measuredSize(maxWidth: CGFloat? = nil) -> CGSize {
        CGSize(width: maxWidth ?? 20, height: 20)
    }
    func measuredSize(boxWidth currentWidth: CGFloat) -> CGSize {
        box == .fixed ? measuredSize(maxWidth: currentWidth) : measuredSize()
    }
}

private func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
}

@main
private enum CanvasPagesCheck {
    static func main() throws {
        checkLayerOrder()
        let left = Node(name: "Left", frame: CGRect(x: 10, y: 10, width: 20, height: 20),
                        content: .rectangle(RectangleShape()))
        let right = Node(name: "Right", frame: CGRect(x: 40, y: 10, width: 20, height: 20),
                         content: .rectangle(RectangleShape()))
        let relationship = AnchoredRelationship(
            kind: .controls,
            subject: RelationshipEndpoint(nodeID: left.id),
            target: RelationshipEndpoint(nodeID: right.id))
        let board = Artboard(name: "Board", frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let first = CanvasPage(name: "Flows", artboards: [board], nodes: [left, right],
                               anchoredRelationships: [relationship])
        let secondBoard = Artboard(name: "Same coordinates", frame: board.frame)
        let second = CanvasPage(name: "Archive", artboards: [secondBoard])
        var document = Document(artboards: [], nodes: [])
        document.pages = [first, second]

        require(document.owningArtboard(of: left.frame, on: first.id)?.id == board.id,
                "first-page ownership did not resolve")
        require(document.owningArtboard(of: left.frame, on: second.id)?.id == secondBoard.id,
                "same-coordinate artboards leaked across page boundaries")

        let source = ComponentSource(name: "Café Button", size: board.frame.size, children: [])
        let instance = Node(name: "Continue", frame: left.frame,
                            content: .instance(ComponentInstance(sourceID: source.id)))
        let hidden = Node(name: "Hidden group", frame: left.frame, isVisible: false,
                          content: .group(children: [Node(name: "Invisible copy", frame: left.frame,
                              content: .instance(ComponentInstance(sourceID: source.id)))]))
        let container = Node(name: "Signup", frame: left.frame, artboardID: board.id,
                             content: .group(children: [instance, hidden]))
        var searchDocument = document
        searchDocument.pages[0].nodes.append(container)
        searchDocument.pages[1].artboards[0].name = board.name
        searchDocument.sources = [source]
        let search = DocumentSearch(document: searchDocument)
        let componentTargets = search.matches("CAFE button", kind: nil, pageID: nil, componentNameOnly: true)
        require(Set(componentTargets.map(\.id)) == [.source(source.id), .instance(pageID: first.id, id: instance.id)],
                "component name search missed a target or exposed an instance in a hidden group")
        let nested = search.matches("flows signup continue", kind: .instance, pageID: first.id, componentNameOnly: false)
        require(nested.map(\.id) == [.instance(pageID: first.id, id: instance.id)]
                && nested.first?.location == "Flows › Board › Signup › Café Button",
                "nested instance lost its artboard or group location")
        let archiveBoards = search.matches("board", kind: .artboard, pageID: second.id, componentNameOnly: false)
        require(archiveBoards.map(\.id) == [.artboard(pageID: second.id, id: secondBoard.id)],
                "the page filter failed to distinguish identically named artboards")

        // Artboard membership has deliberate hysteresis: >50% to enter, any
        // positive overlap to remain, and zero overlap to leave.
        var threshold = Node(name: "Threshold",
                             frame: CGRect(x: 50, y: 0, width: 100, height: 100),
                             content: .rectangle(RectangleShape()))
        require(document.owningArtboard(of: threshold, on: first.id) == nil,
                "exactly 50% overlap should not auto-attach a wall layer")
        threshold.frame.origin.x = 49
        require(document.owningArtboard(of: threshold, on: first.id)?.id == board.id,
                "more than 50% overlap should auto-attach a wall layer")
        threshold.artboardID = board.id
        threshold.frame.origin.x = 99
        require(document.owningArtboard(of: threshold, on: first.id)?.id == board.id,
                "an attached layer should remain owned while a sliver overlaps")
        threshold.frame.origin.x = 100
        require(document.owningArtboard(of: threshold, on: first.id) == nil,
                "an attached layer should detach when completely outside")

        var hysteresisDocument = Document(artboards: [board], nodes: [])
        threshold.frame.origin.x = 99
        threshold.artboardID = board.id
        hysteresisDocument.pages[0].nodes = [threshold]
        let hysteresisData = try JSONEncoder().encode(hysteresisDocument)
        var reopenedHysteresis = try JSONDecoder().decode(Document.self, from: hysteresisData)
        require(reopenedHysteresis.pages[0].nodes[0].artboardID == board.id,
                "sliver ownership did not persist through save/open")
        reopenedHysteresis.pages[0].nodes[0].frame.origin.x = 100
        reopenedHysteresis.reconcileArtboardOwnership(on: reopenedHysteresis.pages[0].id)
        require(reopenedHysteresis.pages[0].nodes[0].artboardID == nil,
                "zero-overlap ownership was not cleared during reconciliation")

        // Unmanaged groups use current descendant geometry, not a stale group
        // frame. This models resizing/moving children after the group was created.
        let resizedChild = Node(name: "Resized child",
                                frame: CGRect(x: -201, y: 0, width: 100, height: 100),
                                content: .rectangle(RectangleShape()))
        let resizedGroup = Node(name: "Resized group",
                                frame: CGRect(x: 250, y: 0, width: 10, height: 10),
                                content: .group(children: [resizedChild]))
        require(document.artboardOwnershipBounds(of: resizedGroup).minX == 49,
                "group ownership bounds did not follow resized descendants")
        require(document.owningArtboard(of: resizedGroup, on: first.id)?.id == board.id,
                "resized descendant geometry did not drive artboard entry")

        // Automatic artboard placement treats visible, loose wall artwork as
        // occupied space. Existing-board children do not become duplicate
        // obstacles, and hidden wall layers do not reserve invisible space.
        let wall = Node(name: "Wall swatch",
                        frame: CGRect(x: 220, y: 0, width: 80, height: 80),
                        content: .rectangle(RectangleShape()))
        var hiddenWall = Node(name: "Hidden wall note",
                              frame: CGRect(x: 320, y: 0, width: 100, height: 100),
                              content: .rectangle(RectangleShape()))
        hiddenWall.isVisible = false
        var placementDocument = Document(artboards: [], nodes: [])
        placementDocument.pages = [CanvasPage(name: "Wall",
                                               artboards: [board],
                                               nodes: [left, wall, hiddenWall])]
        let placementPageID = placementDocument.pages[0].id
        let preferred = CGRect(x: 120, y: 0, width: 100, height: 100)
        let placed = placementDocument.availableArtboardFrame(
            preferred: preferred, on: placementPageID, spacing: 20)
        require(placed == CGRect(x: 320, y: 0, width: 100, height: 100),
                "automatic artboard placement did not clear visible wall artwork")
        require(!placed.intersects(wall.frame),
                "automatic artboard placement still overlaps the wall layer")

        var owned = left
        owned.artboardID = board.id
        placementDocument.pages[0].nodes = [owned]
        let besideBoard = placementDocument.availableArtboardFrame(
            preferred: preferred, on: placementPageID, spacing: 20)
        require(besideBoard == preferred,
                "an existing artboard child incorrectly reserved wall space twice")

        placementDocument.pages[0].nodes = [hiddenWall]
        let ignoringHidden = placementDocument.availableArtboardFrame(
            preferred: CGRect(x: 320, y: 0, width: 100, height: 100),
            on: placementPageID, spacing: 20)
        require(ignoringHidden.origin.x == 320,
                "a hidden wall layer incorrectly blocked automatic placement")

        // A mask's clip shape reduces membership geometry even when the content and
        // container extend far onto the wall.
        let maskContent = Node(name: "Wide content",
                               frame: CGRect(x: 0, y: 0, width: 1_000, height: 100),
                               content: .rectangle(RectangleShape()))
        var maskShape = Node(name: "Crop",
                             frame: CGRect(x: 990, y: 0, width: 10, height: 100),
                             content: .rectangle(RectangleShape()))
        maskShape.isMaskShape = true
        var mask = Node(name: "Mask", frame: CGRect(x: -990, y: 0, width: 1_000, height: 100),
                        content: .group(children: [maskContent, maskShape]))
        mask.isMask = true
        let maskBounds = document.artboardOwnershipBounds(of: mask)
        require(maskBounds == CGRect(x: 0, y: 0, width: 10, height: 100),
                "mask ownership bounds did not reduce to the visible crop")
        require(document.owningArtboard(of: mask, on: first.id)?.id == board.id,
                "masked visible geometry did not drive artboard entry")

        let copy = Document.duplicatingPage(first, named: "Flows copy")
        require(copy.id != first.id && copy.artboards[0].id != board.id,
                "duplicated page/artboard ids were reused")
        require(Set(copy.nodes.map(\.id)).isDisjoint(with: Set(first.nodes.map(\.id))),
                "duplicated page node ids were reused")
        let copiedIDs = Set(copy.nodes.map(\.id))
        require(copiedIDs.contains(copy.anchoredRelationships[0].subject.nodeID)
                && copiedIDs.contains(copy.anchoredRelationships[0].target.nodeID),
                "page-root relationship did not retarget to duplicated nodes")

        let encoded = try JSONEncoder().encode(document)
        let roundTrip = try JSONDecoder().decode(Document.self, from: encoded)
        require(roundTrip.pages.map(\.name) == ["Flows", "Archive"],
                "page names/order did not round-trip")
        require(roundTrip.pages[0].nodes.count == 2 && roundTrip.pages[1].artboards.count == 1,
                "page content did not round-trip")

        // Simulate a v2 single-canvas file by replacing the new `pages` key with
        // its legacy root arrays. Opening it must create one default canvas page.
        var legacy = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        let pageJSON = (legacy.removeValue(forKey: "pages") as! [[String: Any]])[0]
        legacy["schemaVersion"] = 2
        legacy["formatVersion"] = 2
        legacy["artboards"] = pageJSON["artboards"]
        legacy["nodes"] = pageJSON["nodes"]
        legacy["guides"] = pageJSON["guides"]
        legacy["anchoredRelationships"] = pageJSON["anchoredRelationships"]
        let legacyData = try JSONSerialization.data(withJSONObject: legacy)
        let migrated = try JSONDecoder().decode(Document.self, from: legacyData)
        require(migrated.pages.count == 1 && migrated.pages[0].nodes.count == 2,
                "legacy single-canvas document did not migrate into Page 1")

        print("ok: canvas pages isolate and persist hysteretic group/mask ownership, avoid loose wall artwork during automatic artboard placement, deep-duplicate, round-trip, and migrate v2 documents")
    }

    private static func checkLayerOrder() {
        let a = Artboard(name: "A", frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        // B overlaps A. Keep other section slots fixed even when they could overlap in the render.
        let b = Artboard(name: "B", frame: CGRect(x: 50, y: 0, width: 100, height: 100))
        func shape(_ name: String, x: CGFloat, owner: UUID? = nil) -> Node {
            Node(name: name, frame: CGRect(x: x, y: 10, width: 10, height: 10),
                 artboardID: owner, content: .rectangle(RectangleShape()))
        }
        let a1 = shape("A1", x: 58, owner: a.id)
        let a2 = shape("A2", x: 58, owner: a.id)
        let a3 = shape("A3", x: 58, owner: a.id)
        let b1 = shape("B1", x: 58, owner: b.id)
        let wall1 = shape("Wall 1", x: 200)
        let wall2 = shape("Wall 2", x: 210)
        let c1 = shape("Child 1", x: 10)
        let c2 = shape("Child 2", x: 10)
        let group = Node(name: "Group", frame: CGRect(x: 70, y: 10, width: 30, height: 30),
                         artboardID: b.id, content: .group(children: [c1, c2]))
        let original = [a1, b1, wall1, a2, group, wall2, a3]
        let model = Document(artboards: [a, b], nodes: original)
        let pageID = model.pages.first?.id
        func section(_ node: Node) -> UUID? { model.owningArtboard(of: node, on: pageID)?.id }
        require(section(a1) == a.id && section(b1) == b.id && section(wall1) == nil,
                "layer-order fixture must have independent overlapping artboard stacks and a Wall stack")

        var nodes = original
        require(LayerStackOrder.forward.apply(to: &nodes, selection: [a1.id, wall1.id, c1.id], rootSection: section),
                "one step must change three independent stacks")
        require(nodes.map(\.id) == [a2.id, b1.id, wall2.id, a1.id, group.id, wall1.id, a3.id],
                "steps moved a layer across the wrong stack slot")
        if case .group(let children) = nodes[4].content {
            require(children.map(\.id) == [c2.id, c1.id], "nested selection must step within its group")
        } else {
            require(false, "reorder changed group content")
        }
        require(LayerStackOrder.backward.apply(to: &nodes, selection: [a1.id, wall1.id, c1.id], rootSection: section),
                "backward must reverse the three scoped steps")
        require(nodes.map(\.id) == original.map(\.id), "reverse steps did not restore original slots")
        require(LayerStackOrder.front.apply(to: &nodes, selection: [a1.id, a2.id], rootSection: section),
                "bring to front must move the selection to the end of the artboard stack")
        require(nodes.map(\.id) == [a3.id, b1.id, wall1.id, a1.id, group.id, wall2.id, a2.id],
                "bring to front altered the relative order of the selection or independent stack slots")
        require(!LayerStackOrder.front.apply(to: &nodes, selection: [a1.id, a2.id], rootSection: section),
                "an already-front selection must be a no-op")
        require(!LayerStackOrder.backward.apply(to: &nodes, selection: [b1.id], rootSection: section),
                "the first layer has no backward step within its stack")
        require(LayerStackOrder.back.apply(to: &nodes, selection: [a1.id, a2.id], rootSection: section),
                "send to back must move the selection to the start of the artboard stack")
        require(nodes.map(\.id) == original.map(\.id), "send to back altered unrelated slots")

        var sourceNodes = [c1, c2]
        require(LayerStackOrder.forward.apply(to: &sourceNodes, selection: [c1.id]),
                "source and pattern editors must keep their single root stack")
        require(sourceNodes.map(\.id) == [c2.id, c1.id], "source order did not change")
        print("ok: layer order steps and extremes stay within visible stacks and groups, with boundary no-ops")
    }
}
